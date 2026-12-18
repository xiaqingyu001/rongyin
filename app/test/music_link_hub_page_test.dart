import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/music_link_hub_page.dart';

void main() {

  group('music link URL validation', () {
    test('accepts HTTPS URLs without embedded credentials', () {
      expect(
        isSafeExternalMusicUri(Uri.parse('https://music.163.com/song?id=1')),
        isTrue,
      );
      expect(
        isSafeExternalMusicUri(Uri.parse('http://music.163.com/song?id=1')),
        isFalse,
      );
      expect(
        isSafeExternalMusicUri(Uri.parse('https://user:pass@music.163.com/song')),
        isFalse,
      );
    });

    test('recognizes only exact provider domains and their subdomains', () {
      expect(
        musicProviderForUri(Uri.parse('https://y.qq.com/song')),
        'QQ音乐',
      );
      expect(
        musicProviderForUri(Uri.parse('https://music.163.com/song')),
        '网易云音乐',
      );
      expect(
        musicProviderForUri(Uri.parse('https://kugou.com/song')),
        '酷狗音乐',
      );
      expect(
        musicProviderForUri(Uri.parse('https://kugou.com.attacker.example/song')),
        '其他平台',
      );
      expect(
        musicProviderForUri(Uri.parse('https://notkuwo.cn/song')),
        '其他平台',
      );
      expect(
        musicProviderForUri(Uri.parse('https://v.douyin.com/abc')),
        '其他平台',
      );
    });
  });

  group('ExternalMusicLink', () {
    test('round-trips source and URL metadata', () {
      const original = ExternalMusicLink(
        id: 'link-1',
        title: '测试歌曲',
        url: 'https://music.163.com/#/song?id=123',
        provider: '网易云音乐',
        addedAt: 1766000000000,
      );

      final restored = ExternalMusicLink.fromJson(original.toJson());

      expect(restored.id, original.id);
      expect(restored.title, original.title);
      expect(restored.url, original.url);
      expect(restored.provider, original.provider);
      expect(restored.addedAt, original.addedAt);
    });

    test('uses safe defaults for optional metadata', () {
      final restored = ExternalMusicLink.fromJson({
        'id': 'link-2',
        'url': 'https://example.com/song',
      });

      expect(restored.title, '未命名歌曲');
      expect(restored.provider, '其他平台');
      expect(restored.addedAt, 0);
    });
  });
}
