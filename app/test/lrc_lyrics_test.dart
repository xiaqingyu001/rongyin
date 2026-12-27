import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/lrc_lyrics.dart';

void main() {
  group('LrcLyrics.parse', () {
    test('parses hundredths and milliseconds', () {
      final lines = LrcLyrics.parse('[00:01.25]First\n[00:02.375]Second');

      expect(lines, hasLength(2));
      expect(lines[0].timestamp, const Duration(milliseconds: 1250));
      expect(lines[1].timestamp, const Duration(milliseconds: 2375));
    });

    test('expands multiple timestamps on one line', () {
      final lines = LrcLyrics.parse('[00:01.00][00:03.00]Repeated line');

      expect(lines, hasLength(2));
      expect(lines.map((line) => line.timestamp.inSeconds), [1, 3]);
      expect(lines.every((line) => line.text == 'Repeated line'), isTrue);
    });

    test('applies positive and negative offsets', () {
      final positive = LrcLyrics.parse('[offset:+500]\n[00:01.00]A');
      final negative = LrcLyrics.parse('[offset:-500]\n[00:01.00]A');

      expect(positive.single.timestamp, const Duration(milliseconds: 1500));
      expect(negative.single.timestamp, const Duration(milliseconds: 500));
    });

    test('ignores malformed timestamps and metadata', () {
      final lines = LrcLyrics.parse(
        '[ar:Artist]\n[00:61.00]Invalid\n[00:04.00]Valid',
      );

      expect(lines, hasLength(1));
      expect(lines.single.text, 'Valid');
    });

    test('returns no timed lines for plain text', () {
      expect(LrcLyrics.parse('First line\nSecond line'), isEmpty);
      expect(
        LrcLyrics.parsePlainText(' First line \n\nSecond line '),
        ['First line', 'Second line'],
      );
    });
  });

  group('LrcLyrics.indexAt', () {
    final lines = LrcLyrics.parse(
      '[00:01.00]First\n[00:02.00]Second\n[00:04.00]Third',
    );

    test('returns no line before the first timestamp', () {
      expect(LrcLyrics.indexAt(lines, Duration.zero), -1);
    });

    test('returns the active line at and between timestamps', () {
      expect(
        LrcLyrics.textAt(lines, const Duration(milliseconds: 1000)),
        'First',
      );
      expect(
        LrcLyrics.textAt(lines, const Duration(milliseconds: 3500)),
        'Second',
      );
      expect(
        LrcLyrics.textAt(lines, const Duration(seconds: 5)),
        'Third',
      );
    });
  });
}
