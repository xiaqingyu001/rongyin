import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'audio_file_sample.dart';

Future<String> saveAudioFile({
  required String id,
  required String name,
  String? sourcePath,
  Uint8List? bytes,
}) async {
  if (!RegExp(r'^[A-Za-z0-9_-]{1,128}
    throw const FormatException('浏览器未提供音频数据，请重新选择文件。');
  }
  if (bytes.length > 3 * 1024 * 1024) {
    throw const FormatException('Flutter 网页预览暂限制单首歌曲 3 MB；请使用原 Web 版导入较大的音乐文件。');
  }
  final ext = name.split('.').last.toLowerCase();
  final mime = switch (ext) {
    'mp3' => 'audio/mpeg',
    'wav' => 'audio/wav',
    'ogg' => 'audio/ogg',
    'm4a' => 'audio/mp4',
    'aac' => 'audio/aac',
    'flac' => 'audio/flac',
    'opus' => 'audio/opus',
    _ => 'application/octet-stream',
  };
  final uri = 'data:$mime;base64,${base64Encode(bytes)}';
  final prefs = await SharedPreferences.getInstance();
  final saved = await prefs.setString('music_blob_$id', uri);
  if (!saved) throw StateError('设备未能保存网页音频数据。');
  return uri;
}

Future<void> removeAudioFile(String id, String location) async {
  if (!RegExp(r'^[A-Za-z0-9_-]{1,128}

Future<AudioFileSample> readAudioFileSample(String location) async {
  final prefix = location.indexOf(',');
  if (prefix < 0 || !location.startsWith('data:')) {
    throw const FormatException('网页音频数据格式无法识别。');
  }
  final encoded = location.substring(prefix + 1);
  final totalLength = base64.normalize(encoded).length * 3 ~/ 4 -
      (encoded.endsWith('==') ? 2 : encoded.endsWith('=') ? 1 : 0);
  const maxHeaderBytes = 1024 * 1024;
  final headerChars = ((maxHeaderBytes + 2) ~/ 3) * 4;
  final headerEncoded = encoded.substring(
    0,
    encoded.length < headerChars ? encoded.length : headerChars,
  );
  return AudioFileSample(
    headerBytes: Uint8List.fromList(base64Decode(headerEncoded)),
    totalLength: totalLength,
  );
}
).hasMatch(id)) {
    throw ArgumentError.value(id, 'id', 'Invalid music storage identifier');
  }
  if (bytes == null || bytes.isEmpty) {
    throw const FormatException('浏览器未提供音频数据，请重新选择文件。');
  }
  if (bytes.length > 3 * 1024 * 1024) {
    throw const FormatException('Flutter 网页预览暂限制单首歌曲 3 MB；请使用原 Web 版导入较大的音乐文件。');
  }
  final ext = name.split('.').last.toLowerCase();
  final mime = switch (ext) {
    'mp3' => 'audio/mpeg',
    'wav' => 'audio/wav',
    'ogg' => 'audio/ogg',
    'm4a' => 'audio/mp4',
    'aac' => 'audio/aac',
    'flac' => 'audio/flac',
    'opus' => 'audio/opus',
    _ => 'application/octet-stream',
  };
  final uri = 'data:$mime;base64,${base64Encode(bytes)}';
  final prefs = await SharedPreferences.getInstance();
  final saved = await prefs.setString('music_blob_$id', uri);
  if (!saved) {
    throw StateError('浏览器未能保存音频数据，请检查可用存储空间后重试。');
  }
  return uri;
}

Future<void> removeAudioFile(String id, String location) async {
  final prefs = await SharedPreferences.getInstance();
  final removed = await prefs.remove('music_blob_$id');
  if (!removed) {
    throw StateError('浏览器未能清理音频数据。');
  }
}

Future<AudioFileSample> readAudioFileSample(String location) async {
  final prefix = location.indexOf(',');
  if (prefix < 0 || !location.startsWith('data:')) {
    throw const FormatException('网页音频数据格式无法识别。');
  }
  final encoded = location.substring(prefix + 1);
  final totalLength = base64.normalize(encoded).length * 3 ~/ 4 -
      (encoded.endsWith('==') ? 2 : encoded.endsWith('=') ? 1 : 0);
  const maxHeaderBytes = 1024 * 1024;
  final headerChars = ((maxHeaderBytes + 2) ~/ 3) * 4;
  final headerEncoded = encoded.substring(
    0,
    encoded.length < headerChars ? encoded.length : headerChars,
  );
  return AudioFileSample(
    headerBytes: Uint8List.fromList(base64Decode(headerEncoded)),
    totalLength: totalLength,
  );
}
).hasMatch(id)) {
    throw ArgumentError.value(id, 'id', 'Invalid music storage identifier');
  }
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove('music_blob_$id');
}

Future<AudioFileSample> readAudioFileSample(String location) async {
  final prefix = location.indexOf(',');
  if (prefix < 0 || !location.startsWith('data:')) {
    throw const FormatException('网页音频数据格式无法识别。');
  }
  final encoded = location.substring(prefix + 1);
  final totalLength = base64.normalize(encoded).length * 3 ~/ 4 -
      (encoded.endsWith('==') ? 2 : encoded.endsWith('=') ? 1 : 0);
  const maxHeaderBytes = 1024 * 1024;
  final headerChars = ((maxHeaderBytes + 2) ~/ 3) * 4;
  final headerEncoded = encoded.substring(
    0,
    encoded.length < headerChars ? encoded.length : headerChars,
  );
  return AudioFileSample(
    headerBytes: Uint8List.fromList(base64Decode(headerEncoded)),
    totalLength: totalLength,
  );
}
).hasMatch(id)) {
    throw ArgumentError.value(id, 'id', 'Invalid music storage identifier');
  }
  if (bytes == null || bytes.isEmpty) {
    throw const FormatException('浏览器未提供音频数据，请重新选择文件。');
  }
  if (bytes.length > 3 * 1024 * 1024) {
    throw const FormatException('Flutter 网页预览暂限制单首歌曲 3 MB；请使用原 Web 版导入较大的音乐文件。');
  }
  final ext = name.split('.').last.toLowerCase();
  final mime = switch (ext) {
    'mp3' => 'audio/mpeg',
    'wav' => 'audio/wav',
    'ogg' => 'audio/ogg',
    'm4a' => 'audio/mp4',
    'aac' => 'audio/aac',
    'flac' => 'audio/flac',
    'opus' => 'audio/opus',
    _ => 'application/octet-stream',
  };
  final uri = 'data:$mime;base64,${base64Encode(bytes)}';
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('music_blob_$id', uri);
  return uri;
}

Future<void> removeAudioFile(String id, String location) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove('music_blob_$id');
}

Future<AudioFileSample> readAudioFileSample(String location) async {
  final prefix = location.indexOf(',');
  if (prefix < 0 || !location.startsWith('data:')) {
    throw const FormatException('网页音频数据格式无法识别。');
  }
  final encoded = location.substring(prefix + 1);
  final totalLength = base64.normalize(encoded).length * 3 ~/ 4 -
      (encoded.endsWith('==') ? 2 : encoded.endsWith('=') ? 1 : 0);
  const maxHeaderBytes = 1024 * 1024;
  final headerChars = ((maxHeaderBytes + 2) ~/ 3) * 4;
  final headerEncoded = encoded.substring(
    0,
    encoded.length < headerChars ? encoded.length : headerChars,
  );
  return AudioFileSample(
    headerBytes: Uint8List.fromList(base64Decode(headerEncoded)),
    totalLength: totalLength,
  );
}
