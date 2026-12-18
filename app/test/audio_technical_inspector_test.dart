import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/audio_technical_inspector.dart';

Uint8List _wavFixture() {
  final bytes = Uint8List(176444);
  final data = ByteData.sublistView(bytes);
  void ascii(int offset, String value) {
    for (var i = 0; i < value.length; i++) {
      bytes[offset + i] = value.codeUnitAt(i);
    }
  }

  ascii(0, 'RIFF');
  data.setUint32(4, 176436, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 2, Endian.little);
  data.setUint32(24, 44100, Endian.little);
  data.setUint32(28, 176400, Endian.little);
  data.setUint16(32, 4, Endian.little);
  data.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  data.setUint32(40, 176400, Endian.little);
  return bytes;
}

void main() {
  group('inspectAudioBytes', () {
    test('reads WAV format, sample rate, bit depth and channels', () {
      final info = inspectAudioBytes(_wavFixture());

      expect(info.format, 'WAV');
      expect(info.sampleRate, 44100);
      expect(info.bitDepth, 16);
      expect(info.channels, 2);
      expect(info.durationMs, 1000);
      expect(info.warnings, isEmpty);
    });

    test('does not invent technical properties for unknown data', () {
      final info = inspectAudioBytes(Uint8List.fromList([1, 2, 3, 4, 5]));

      expect(info.format, '无法识别');
      expect(info.sampleRate, isNull);
      expect(info.bitDepth, isNull);
      expect(info.channels, isNull);
      expect(info.warnings, isNotEmpty);
    });

    test('reports empty input explicitly', () {
      final info = inspectAudioBytes(Uint8List(0));

      expect(info.format, '空文件');
      expect(info.warnings, isNotEmpty);
    });
  });
}
