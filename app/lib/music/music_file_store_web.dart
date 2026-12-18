import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

Future<String> saveAudioFile({
  required String id,
  required String name,
  String? sourcePath,
  Uint8List? bytes,
}) async {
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

Future<Uint8List> readAudioFileBytes(String location) async {
  final prefix = location.indexOf(',');
  if (prefix < 0 || !location.startsWith('data:')) throw const FormatException('网页音频数据格式无法识别。');
  return Uint8List.fromList(base64Decode(location.substring(prefix + 1)));
}
