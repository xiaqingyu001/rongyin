import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/music_track.dart';

void main() {
  group('MusicTrack', () {
    test('reads legacy v1 local-library records', () {
      final track = MusicTrack.fromJson({
        'id': 'legacy-1',
        'name': '旧曲目.mp3',
        'location': '/music/legacy-1.mp3',
        'size': 2048,
        'importedAt': 1700000000000,
      });

      expect(track.id, 'legacy-1');
      expect(track.name, '旧曲目.mp3');
      expect(track.sourceType, MusicSourceType.local);
      expect(track.artist, isNull);
      expect(track.durationMs, isNull);
    });

    test('round-trips extended cross-platform metadata', () {
      const original = MusicTrack(
        id: 'track-2',
        name: '测试曲目.flac',
        location: 'content://local/track-2',
        size: 4096,
        importedAt: 1700000000000,
        sourceType: MusicSourceType.userUpload,
        artist: '绒音测试艺术家',
        album: '测试专辑',
        durationMs: 185000,
        mimeType: 'audio/flac',
        artworkLocation: 'https://cdn.example.test/artwork/track-2.jpg',
      );

      final restored = MusicTrack.fromJson(original.toJson());

      expect(restored.id, original.id);
      expect(restored.sourceType, MusicSourceType.userUpload);
      expect(restored.artist, original.artist);
      expect(restored.album, original.album);
      expect(restored.durationMs, original.durationMs);
      expect(restored.mimeType, original.mimeType);
      expect(restored.artworkLocation, original.artworkLocation);
    });

    test('rejects records without a usable identifier or locator', () {
      expect(
        () => MusicTrack.fromJson({'name': 'missing-id', 'location': '/a'}),
        throwsFormatException,
      );
      expect(
        () => MusicTrack.fromJson({'id': 'missing-location'}),
        throwsFormatException,
      );
    });

    test('falls back to local source for unknown future source values', () {
      final track = MusicTrack.fromJson({
        'id': 'future-source',
        'location': '/music/future-source.mp3',
        'sourceType': 'unknown-provider',
      });

      expect(track.sourceType, MusicSourceType.local);
    });
  });
}
