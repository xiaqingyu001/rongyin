import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/music_track.dart';

void main() {
  group('MusicTrack persistence', () {
    test('round-trips core track metadata', () {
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

    test('loads legacy entries without audio metadata', () {
      final track = MusicTrack.fromJson({
        'id': 'legacy-track',
        'location': '/music/legacy.mp3',
      });

      expect(track.name, '未命名音频');
      expect(track.size, 0);
      expect(track.importedAt, 0);
      expect(track.audioInfo, isNull);
    });

    test('round-trips inspected audio metadata', () {
      const original = MusicTrack(
        id: 'track-2',
        name: '新歌曲.wav',
        location: '/app/rongyin_music/track-2.wav',
        size: 8192,
        importedAt: 200,
        audioInfo: {
          'format': 'WAV',
          'sampleRate': 48000,
          'bitDepth': 24,
          'channels': 2,
        },
      );

      final restored = MusicTrack.fromJson(original.toJson());

      expect(restored.audioInfo?['format'], 'WAV');
      expect(restored.audioInfo?['sampleRate'], 48000);
      expect(restored.audioInfo?['bitDepth'], 24);
      expect(restored.audioInfo?['channels'], 2);
    });
  });
}
