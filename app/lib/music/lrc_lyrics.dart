/// Parsed LRC lyrics with millisecond-accurate timestamps.
class LyricLine {
  const LyricLine({required this.timestamp, required this.text});

  final Duration timestamp;
  final String text;
}

/// Utilities for parsing LRC text and finding the active lyric line.
class LrcLyrics {
  LrcLyrics._();

  static final RegExp _timestampPattern =
      RegExp(r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');
  static final RegExp _offsetPattern =
      RegExp(r'\[offset:([+-]?\d+)\]', caseSensitive: false);

  /// Parses standard LRC timestamps, multiple timestamps per line and offset.
  ///
  /// Plain-text lines and metadata tags are intentionally ignored here. They
  /// can be displayed separately as unsynchronized lyrics.
  static List<LyricLine> parse(String source) {
    if (source.trim().isEmpty) return const [];

    var offsetMilliseconds = 0;
    for (final match in _offsetPattern.allMatches(source)) {
      offsetMilliseconds = int.tryParse(match.group(1) ?? '') ?? 0;
    }

    final result = <LyricLine>[];
    for (final rawLine in source.split(RegExp(r'\r?\n'))) {
      final matches = _timestampPattern.allMatches(rawLine).toList();
      if (matches.isEmpty) continue;

      final text = rawLine.replaceAll(_timestampPattern, '').trim();
      if (text.isEmpty) continue;

      for (final match in matches) {
        final minutes = int.tryParse(match.group(1) ?? '');
        final seconds = int.tryParse(match.group(2) ?? '');
        if (minutes == null || seconds == null || seconds > 59) continue;

        final fraction = match.group(3) ?? '';
        final milliseconds = fraction.isEmpty
            ? 0
            : int.parse(fraction.padRight(3, '0').substring(0, 3));
        final totalMilliseconds =
            (minutes * 60 + seconds) * 1000 +
            milliseconds +
            offsetMilliseconds;
        result.add(LyricLine(
          timestamp: Duration(milliseconds: totalMilliseconds < 0 ? 0 : totalMilliseconds),
          text: text,
        ));
      }
    }

    result.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return List<LyricLine>.unmodifiable(result);
  }

  /// Returns the index of the last line whose timestamp is <= [position].
  /// Returns -1 when playback has not reached the first lyric timestamp.
  static int indexAt(List<LyricLine> lines, Duration position) {
    var low = 0;
    var high = lines.length;
    while (low < high) {
      final middle = low + ((high - low) >> 1);
      if (lines[middle].timestamp <= position) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low - 1;
  }

  static String? textAt(List<LyricLine> lines, Duration position) {
    final index = indexAt(lines, position);
    return index < 0 ? null : lines[index].text;
  }

  /// Splits plain lyrics into readable lines without inventing timestamps.
  static List<String> parsePlainText(String source) => source
      .split(RegExp(r'\r?\n'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList(growable: false);
}
