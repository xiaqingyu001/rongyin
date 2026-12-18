import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/audio_info_presentation.dart';

void main() {
  group('audioInfoSummary', () {
    test('shows verified technical fields in a compact summary', () {
      expect(
        audioInfoSummary({
          'format': 'WAV',
          'sampleRate': 48000,
          'bitDepth': 24,
          'channels': 2,
        }, 1024),
        'WAV · 48.0 kHz · 24 bit · 2 声道',
      );
    });

    test('falls back to file size when metadata is absent', () {
      expect(audioInfoSummary(null, 1024), '1.0 KB');
    });

    test('does not invent missing technical fields', () {
      expect(audioInfoSummary({'format': 'MP3'}, 2048), 'MP3');
    });
  });
}
