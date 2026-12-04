import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<String> saveAudioFile({
  required String id,
  required String name,
  String? sourcePath,
  Uint8List? bytes,
}) async {
  final root = await getApplicationDocumentsDirectory();
  final folder = Directory('${root.path}/rongyin_music');
  if (!await folder.exists()) await folder.create(recursive: true);
  final extension = name.contains('.') ? '.${name.split('.').last}' : '.audio';
  final destination = File('${folder.path}/$id$extension');
  if (sourcePath != null && sourcePath.isNotEmpty) {
    await File(sourcePath).copy(destination.path);
  } else if (bytes != null) {
    await destination.writeAsBytes(bytes, flush: true);
  } else {
    throw const FileSystemException('文件读取不到，请重新选择。');
  }
  return destination.path;
}

Future<void> removeAudioFile(String id, String location) async {
  final file = File(location);
  if (await file.exists()) await file.delete();
}
