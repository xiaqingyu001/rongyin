import 'dart:typed_data';

import 'audio_file_sample.dart';

Future<String> saveAudioFile({
  required String id,
  required String name,
  String? sourcePath,
  Uint8List? bytes,
}) => throw UnsupportedError('当前平台暂不支持本地音频文件保存。');

Future<void> removeAudioFile(String id, String location) async {}

Future<AudioFileSample> readAudioFileSample(String location) => throw UnsupportedError('当前平台不支持读取音频文件。');
