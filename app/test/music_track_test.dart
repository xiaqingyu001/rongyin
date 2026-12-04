import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/music_home_page.dart';

void main() {
  test('local music track metadata survives JSON round trip', () {
    const original = MusicTrack(
      id: 'track-1',
      name: '测试歌曲.mp3',
      location: '/app/rongyin_music/track-1.mp3',
      size: 1024,
      importedAt: 1760000000000,
    );

    final restored = MusicTrack.fromJson(original.toJson());

    expect(restored.id, original.id);
    expect(restored.name, original.name);
    expect(restored.location, original.location);
    expect(restored.size, original.size);
    expect(restored.importedAt, original.importedAt);
  });

  test('track metadata reads safe defaults for optional fields', () {
    final track = MusicTrack.fromJson({
      'id': 'legacy-track',
      'location': '/music/legacy.mp3',
    });

    expect(track.name, '未命名音频');
    expect(track.size, 0);
    expect(track.importedAt, 0);
  });
}
