import 'dart:typed_data';

Future<String> saveAudioFile({
  required String id,
  required String name,
  String? sourcePath,
  Uint8List? bytes,
}) => throw UnsupportedError('当前平台暂不支持本地音频文件保存。');

Future<void> removeAudioFile(String id, String location) async {}


Future<String> resolveAudioFile({
  required String id,
  required String location,
}) async => location;
