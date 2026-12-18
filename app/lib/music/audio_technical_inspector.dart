import 'dart:convert';
import 'dart:typed_data';

import 'audio_file_sample.dart';

/// Conservative, header-based audio inspection. Unknown values stay null;
/// this utility never invents a bit depth or upgrades a lossy source.
class AudioTechnicalInfo {
  const AudioTechnicalInfo({
    required this.format,
    this.durationMs,
    this.sampleRate,
    this.bitDepth,
    this.channels,
    this.bitrateKbps,
    this.title,
    this.artist,
    this.album,
    this.warnings = const [],
  });

  final String format;
  final int? durationMs;
  final int? sampleRate;
  final int? bitDepth;
  final int? channels;
  final int? bitrateKbps;
  final String? title;
  final String? artist;
  final String? album;
  final List<String> warnings;

  Map<String, dynamic> toJson() => {
    'schemaVersion': 1,
    'format': format,
    'durationMs': durationMs,
    'sampleRate': sampleRate,
    'bitDepth': bitDepth,
    'channels': channels,
    'bitrateKbps': bitrateKbps,
    'title': title,
    'artist': artist,
    'album': album,
    'warnings': warnings,
  };

  factory AudioTechnicalInfo.fromJson(Map<String, dynamic> json) =>
      AudioTechnicalInfo(
        format: json['format'] as String? ?? '未知格式',
        durationMs: (json['durationMs'] as num?)?.toInt(),
        sampleRate: (json['sampleRate'] as num?)?.toInt(),
        bitDepth: (json['bitDepth'] as num?)?.toInt(),
        channels: (json['channels'] as num?)?.toInt(),
        bitrateKbps: (json['bitrateKbps'] as num?)?.toInt(),
        title: json['title'] as String?,
        artist: json['artist'] as String?,
        album: json['album'] as String?,
        warnings: (json['warnings'] as List?)?.whereType<String>().toList() ?? const [],
      );
}

AudioTechnicalInfo inspectAudioBytes(Uint8List bytes) =>
    inspectAudioSample(AudioFileSample(headerBytes: bytes, totalLength: bytes.length));

AudioTechnicalInfo inspectAudioSample(AudioFileSample sample) {
  final bytes = sample.headerBytes;
  final totalLength = sample.totalLength;
  if (bytes.isEmpty || totalLength <= 0) {
    return const AudioTechnicalInfo(format: '空文件', warnings: ['文件没有音频数据。']);
  }
  final data = ByteData.sublistView(bytes);
  final tags = _readId3Tags(bytes);
  if (_matches(bytes, 0, const [0x52, 0x49, 0x46, 0x46]) &&
      _matches(bytes, 8, const [0x57, 0x41, 0x56, 0x45])) {
    return _inspectWav(bytes, data, tags, totalLength);
  }
  if (_matches(bytes, 0, const [0x66, 0x4C, 0x61, 0x43])) {
    return _inspectFlac(bytes, data, tags);
  }
  final mp3 = _inspectMp3(bytes, tags, totalLength);
  if (mp3 != null) return mp3;
  final aac = _inspectAac(bytes, totalLength);
  if (aac != null) return aac;
  return AudioTechnicalInfo(
    format: '无法识别',
    title: tags['title'],
    artist: tags['artist'],
    album: tags['album'],
    warnings: const ['未识别到受支持的 WAV、FLAC、MP3 或 ADTS AAC 文件头。'],
  );
}

bool _matches(Uint8List bytes, int offset, List<int> signature) {
  if (offset + signature.length > bytes.length) return false;
  for (var i = 0; i < signature.length; i++) {
    if (bytes[offset + i] != signature[i]) return false;
  }
  return true;
}

AudioTechnicalInfo _inspectWav(
    Uint8List bytes, ByteData data, Map<String, String> tags, int totalLength) {
  var offset = 12;
  int? sampleRate, bitDepth, channels, byteRate, dataSize;
  var truncatedData = false;
  while (offset + 8 <= bytes.length) {
    final chunkId = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final chunkSize = data.getUint32(offset + 4, Endian.little);
    final body = offset + 8;
    if (chunkId == 'fmt ' && chunkSize >= 16 && body + 16 <= bytes.length) {
      channels = data.getUint16(body + 2, Endian.little);
      sampleRate = data.getUint32(body + 4, Endian.little);
      byteRate = data.getUint32(body + 8, Endian.little);
      bitDepth = data.getUint16(body + 14, Endian.little);
    } else if (chunkId == 'data') {
      dataSize = chunkSize;
      truncatedData = body + chunkSize > totalLength;
    }
    final next = body + chunkSize + (chunkSize.isOdd ? 1 : 0);
    if (next <= offset || next > bytes.length) break;
    offset = next;
  }
  final valid = sampleRate != null && sampleRate > 0 &&
      channels != null && channels > 0 && bitDepth != null && bitDepth > 0;
  return AudioTechnicalInfo(
    format: 'WAV',
    sampleRate: valid ? sampleRate : null,
    channels: valid ? channels : null,
    bitDepth: valid ? bitDepth : null,
    durationMs: !truncatedData && byteRate != null && byteRate > 0 && dataSize != null
        ? (dataSize * 1000 ~/ byteRate) : null,
    title: tags['title'],
    artist: tags['artist'],
    album: tags['album'],
    warnings: [
      if (!valid) 'WAV 文件头不完整，部分参数无法确认。',
      if (dataSize == null) 'WAV 数据区未找到，时长无法确认。',
      if (byteRate == null || byteRate <= 0) 'WAV 字节率无效，时长无法确认。',
      if (truncatedData) 'WAV 数据区长度与文件实际大小不符，文件可能不完整。',
    ],
  );
}

AudioTechnicalInfo _inspectFlac(
    Uint8List bytes, ByteData data, Map<String, String> tags) {
  var offset = 4;
  int? sampleRate, channels, bitDepth, durationMs;
  while (offset + 4 <= bytes.length) {
    final header = data.getUint8(offset);
    final last = (header & 0x80) != 0;
    final type = header & 0x7f;
    final length = (data.getUint8(offset + 1) << 16) |
        (data.getUint8(offset + 2) << 8) | data.getUint8(offset + 3);
    final body = offset + 4;
    if (body + length > bytes.length) break;
    if (type == 0 && length >= 34) {
      final packed = data.getUint64(body + 10, Endian.big);
      sampleRate = ((packed >> 44) & 0xfffff).toInt();
      channels = (((packed >> 41) & 0x7) + 1).toInt();
      bitDepth = (((packed >> 36) & 0x1f) + 1).toInt();
      final totalSamples = packed & 0xfffffffff;
      if (sampleRate > 0) durationMs = (totalSamples * 1000 ~/ sampleRate);
    }
    offset = body + length;
    if (last) break;
  }
  final valid = sampleRate != null && sampleRate > 0;
  return AudioTechnicalInfo(
    format: 'FLAC',
    sampleRate: valid ? sampleRate : null,
    channels: valid ? channels : null,
    bitDepth: valid ? bitDepth : null,
    durationMs: durationMs,
    title: tags['title'],
    artist: tags['artist'],
    album: tags['album'],
    warnings: valid ? const [] : const ['未能读取 FLAC STREAMINFO，部分参数无法确认。'],
  );
}

AudioTechnicalInfo? _inspectMp3(Uint8List bytes, Map<String, String> tags, int totalLength) {
  var offset = 0;
  if (_matches(bytes, 0, const [0x49, 0x44, 0x33]) && bytes.length >= 10) {
    final size = ((bytes[6] & 0x7f) << 21) |
        ((bytes[7] & 0x7f) << 14) |
        ((bytes[8] & 0x7f) << 7) | (bytes[9] & 0x7f);
    offset = 10 + size;
  }
  const bitrates = <int>[
    0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0,
  ];
  const rates = <int>[44100, 48000, 32000];
  for (var i = offset; i + 4 <= bytes.length && i < offset + 65536; i++) {
    final header = (bytes[i] << 24) | (bytes[i + 1] << 16) |
        (bytes[i + 2] << 8) | bytes[i + 3];
    if ((header & 0xffe00000) != 0xffe00000) {
      continue;
    }
    final version = (header >> 19) & 3;
    final layer = (header >> 17) & 3;
    final bitrateIndex = (header >> 12) & 15;
    final rateIndex = (header >> 10) & 3;
    if (version == 1 || layer != 1 || bitrateIndex == 0 ||
        bitrateIndex == 15 || rateIndex == 3) {
      continue;
    }
    final bitrate = version == 3
        ? bitrates[bitrateIndex]
        : const <int>[0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0][bitrateIndex];
    final sampleRate = rates[rateIndex] ~/ (version == 3 ? 1 : version == 2 ? 2 : 4);
    final channelMode = (header >> 6) & 3;
    final channels = channelMode == 3 ? 1 : 2;
    final duration = bitrate > 0 ? (totalLength - i) * 8 * 1000 ~/ (bitrate * 1000) : null;
    return AudioTechnicalInfo(
      format: 'MP3',
      sampleRate: sampleRate,
      channels: channels,
      bitrateKbps: bitrate,
      durationMs: duration,
      title: tags['title'],
      artist: tags['artist'],
      album: tags['album'],
      warnings: const ['MP3 位深不适用；时长为基于码率的估算值，VBR 文件可能存在偏差。'],
    );
  }
  return null;
}

AudioTechnicalInfo? _inspectAac(Uint8List bytes, int totalLength) {
  const rates = <int>[96000, 88200, 64000, 48000, 44100, 32000, 24000, 22050,
    16000, 12000, 11025, 8000, 7350];
  for (var i = 0; i + 7 <= bytes.length && i < 65536; i++) {
    if (bytes[i] != 0xff || (bytes[i + 1] & 0xf6) != 0xf0) {
      continue;
    }
    final rateIndex = (bytes[i + 2] >> 2) & 15;
    if (rateIndex >= rates.length) {
      continue;
    }
    final channelConfig = ((bytes[i + 2] & 1) << 2) | (bytes[i + 3] >> 6);
    final frameLength = ((bytes[i + 3] & 3) << 11) |
        (bytes[i + 4] << 3) | (bytes[i + 5] >> 5);
    final sampleRate = rates[rateIndex];
    if (frameLength < 7 || i + frameLength > totalLength) {
      continue;
    }
    const channelCounts = <int?>[null, 1, 2, 3, 4, 5, 6, 8];
    final channels = channelCounts[channelConfig];
    final duration = totalLength * 1024 * 1000 ~/ (frameLength * sampleRate);
    return AudioTechnicalInfo(
      format: 'AAC (ADTS)',
      sampleRate: sampleRate,
      channels: channels,
      durationMs: duration,
      warnings: const ['AAC 位深通常不由 ADTS 帧头提供；时长为粗略估算值。'],
    );
  }
  return null;
}

Map<String, String> _readId3Tags(Uint8List bytes) {
  final result = <String, String>{};
  if (!_matches(bytes, 0, const [0x49, 0x44, 0x33]) || bytes.length < 10) {
    return result;
  }
  final tagSize = ((bytes[6] & 0x7f) << 21) |
      ((bytes[7] & 0x7f) << 14) |
      ((bytes[8] & 0x7f) << 7) | (bytes[9] & 0x7f);
  final end = (10 + tagSize).clamp(10, bytes.length).toInt();
  var offset = 10;
  while (offset + 10 <= end) {
    final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    if (id.trim().isEmpty) break;
    final size = bytes[3] == 4
        ? ((bytes[offset + 4] & 0x7f) << 21) |
            ((bytes[offset + 5] & 0x7f) << 14) |
            ((bytes[offset + 6] & 0x7f) << 7) |
            (bytes[offset + 7] & 0x7f)
        : (bytes[offset + 4] << 24) |
            (bytes[offset + 5] << 16) |
            (bytes[offset + 6] << 8) |
            bytes[offset + 7];
    final body = offset + 10;
    if (size <= 0 || body + size > end) break;
    final key = switch (id) {
      'TIT2' => 'title',
      'TPE1' => 'artist',
      'TALB' => 'album',
      _ => null,
    };
    if (key != null && size > 1) {
      final encoding = bytes[body];
      final raw = bytes.sublist(body + 1, body + size);
      String value;
      try {
        value = switch (encoding) {
          0 => latin1.decode(raw, allowInvalid: true),
          1 => _decodeId3Utf16(raw, littleEndianFromBom: true),
          2 => _decodeId3Utf16(raw, littleEndianFromBom: false),
          3 => utf8.decode(raw, allowMalformed: true),
          _ => '',
        };
      } catch (_) { value = ''; }
      value = value.replaceAll('\u0000', '').trim();
      if (value.isNotEmpty) result[key] = value;
    }
    offset = body + size;
  }
  return result;
}


String _decodeId3Utf16(List<int> bytes, {required bool littleEndianFromBom}) {
  var offset = 0;
  var littleEndian = false;
  if (littleEndianFromBom && bytes.length >= 2) {
    if (bytes[0] == 0xff && bytes[1] == 0xfe) {
      littleEndian = true;
      offset = 2;
    } else if (bytes[0] == 0xfe && bytes[1] == 0xff) {
      offset = 2;
    }
  }
  final codeUnits = <int>[];
  for (var i = offset; i + 1 < bytes.length; i += 2) {
    final unit = littleEndian
        ? bytes[i] | (bytes[i + 1] << 8)
        : (bytes[i] << 8) | bytes[i + 1];
    codeUnits.add(unit);
  }
  return String.fromCharCodes(codeUnits);
}
