import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/music_queue.dart';

void main() {
  group('MusicQueue', () {
    test('selects and navigates without wrapping by default', () {
      final queue = MusicQueue(['a', 'b', 'c']);
      expect(queue.currentTrackId, 'a');
      expect(queue.next(), 'b');
      expect(queue.next(), 'c');
      expect(queue.next(), isNull);
      expect(queue.previous(), 'b');
    });

    test('repeat all wraps in both directions', () {
      final queue = MusicQueue(['a', 'b']);
      queue.repeatMode = MusicRepeatMode.all;
      expect(queue.previous(), 'b');
      expect(queue.next(), 'a');
    });

    test('repeat one restarts only on natural completion', () {
      final queue = MusicQueue(['a', 'b']);
      queue.repeatMode = MusicRepeatMode.one;
      expect(queue.next(), 'b');
      expect(queue.next(trackCompleted: true), 'b');
    });

    test('preserves current item when replacing and removes safely', () {
      final queue = MusicQueue(['a', 'b', 'c']);
      queue.select('b');
      queue.replace(['a', 'b', 'd']);
      expect(queue.currentTrackId, 'b');
      expect(queue.remove('b'), isTrue);
      expect(queue.currentTrackId, 'd');
      expect(queue.remove('missing'), isFalse);
    });

    test('deduplicates identifiers and clears cleanly', () {
      final queue = MusicQueue(['a', 'a', '', 'b']);
      expect(queue.trackIds, ['a', 'b']);
      queue.clear();
      expect(queue.isEmpty, isTrue);
      expect(queue.currentTrackId, isNull);
    });
  });
}
