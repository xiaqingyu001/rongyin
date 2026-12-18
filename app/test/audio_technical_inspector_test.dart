import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/audio_file_sample.dart';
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


Uint8List _flacFixture() {
  final bytes = Uint8List(42);
  final data = ByteData.sublistView(bytes);
  bytes.setRange(0, 4, [0x66, 0x4c, 0x61, 0x43]);
  bytes.setRange(4, 8, [0x80, 0, 0, 34]);
  final packed = (44100 << 44) | (1 << 41) | (15 << 36) | 44100;
  data.setUint64(18, packed, Endian.big);
  return bytes;
}

Uint8List _mp3Fixture() => Uint8List.fromList([
  0xff, 0xfb, 0x90, 0x64,
  ...List<int>.filled(413, 0),
]);

Uint8List _aacFixture() => Uint8List.fromList([
  0xff, 0xf1, 0x50, 0x80, 0x01, 0x7f, 0xfc,
  ...List<int>.filled(1093, 0),
]);


Uint8List _mp3WithId3v24Title() {
  final bytes = Uint8List(25 + 417);
  bytes.setRange(0, 3, [0x49, 0x44, 0x33]);
  bytes[3] = 4;
  bytes[9] = 15;
  bytes.setRange(10, 14, [0x54, 0x49, 0x54, 0x32]);
  bytes[17] = 5;
  bytes[20] = 3;
  bytes.setRange(21, 25, [0x54, 0x65, 0x73, 0x74]);
  bytes.setRange(25, 29, [0xff, 0xfb, 0x90, 0x64]);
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

    test('reads FLAC STREAMINFO fields', () {
      final info = inspectAudioBytes(_flacFixture());

      expect(info.format, 'FLAC');
      expect(info.sampleRate, 44100);
      expect(info.channels, 2);
      expect(info.bitDepth, 16);
      expect(info.durationMs, 1000);
    });

    test('reads MP3 frame parameters without inventing bit depth', () {
      final info = inspectAudioBytes(_mp3Fixture());

      expect(info.format, 'MP3');
      expect(info.sampleRate, 44100);
      expect(info.channels, 2);
      expect(info.bitrateKbps, 128);
      expect(info.bitDepth, isNull);
    });

    test('reads ID3v2.4 UTF-8 title metadata', () {
      final info = inspectAudioBytes(_mp3WithId3v24Title());

      expect(info.format, 'MP3');
      expect(info.title, 'Test');
    });

    test('maps AAC channel configuration seven to eight channels', () {
      final bytes = _aacFixture();
      bytes[2] = 0x51;
      bytes[3] = 0xc0;

      final info = inspectAudioBytes(bytes);

      expect(info.channels, 8);
    });

    test('reads ADTS AAC sample rate and channel configuration', () {
      final info = inspectAudioBytes(_aacFixture());

      expect(info.format, 'AAC (ADTS)');
      expect(info.sampleRate, 44100);
      expect(info.channels, 2);
      expect(info.bitDepth, isNull);
    });

    test('inspects a bounded header while using the real file length', () {
      final fullFile = _wavFixture();
      final sample = AudioFileSample(
        headerBytes: Uint8List.fromList(fullFile.sublist(0, 44)),
        totalLength: fullFile.length,
      );

      final info = inspectAudioSample(sample);

      expect(info.format, 'WAV');
      expect(info.durationMs, 1000);
      expect(info.warnings, isEmpty);
    });

    test('marks a WAV truncated when its declared data exceeds file length', () {
      final info = inspectAudioSample(AudioFileSample(
        headerBytes: Uint8List.fromList(_wavFixture().sublist(0, 44)),
        totalLength: 100,
      ));

      expect(info.durationMs, isNull);
      expect(info.warnings, contains('WAV 数据区长度与文件实际大小不符，文件可能不完整。'));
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
