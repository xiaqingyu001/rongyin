import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'audio_file_sample.dart';

String _validatedStorageId(String id) {
  if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id)) {
    throw ArgumentError.value(id, 'id', 'Invalid music storage identifier');
  }
  return id;
}

String _safeExtension(String name) {
  final leafName = name.replaceAll('\\\\', '/').split('/').last;
  final extension = leafName.contains('.') ? leafName.split('.').last.toLowerCase() : '';
  return RegExp(r'^[a-z0-9]{1,10}$').hasMatch(extension)
      ? '.$extension'
      : '.audio';
}

Future<Directory> _musicFolder() async {
  final root = await getApplicationDocumentsDirectory();
  final folder = Directory('${root.path}/rongyin_music');
  if (!await folder.exists()) await folder.create(recursive: true);
  return folder;
}

Future<String> saveAudioFile({
  required String id,
  required String name,
  String? sourcePath,
  Uint8List? bytes,
}) async {
  final safeId = _validatedStorageId(id);
  final folder = await _musicFolder();
  final destination = File('${folder.path}/$safeId${_safeExtension(name)}');
  try {
    if (sourcePath != null && sourcePath.isNotEmpty) {
      await File(sourcePath).copy(destination.path);
    } else if (bytes != null) {
      await destination.writeAsBytes(bytes, flush: true);
    } else {
      throw const FileSystemException('文件读取不到，请重新选择。');
    }
    return destination.path;
  } catch (_) {
    if (await destination.exists()) await destination.delete();
    rethrow;
  }
}

Future<void> removeAudioFile(String id, String location) async {
  final safeId = _validatedStorageId(id);
  final folder = await _musicFolder();
  final prefix = '$safeId.';
  await for (final entity in folder.list(followLinks: false)) {
    if (entity is File &&
        entity.path.split(Platform.pathSeparator).last.startsWith(prefix)) {
      await entity.delete();
    }
  }
}

Future<AudioFileSample> readAudioFileSample(String location) async {
  final file = File(location);
  final totalLength = await file.length();
  const maxHeaderBytes = 1024 * 1024;
  final handle = await file.open();
  try {
    final bytes = await handle.read(totalLength < maxHeaderBytes ? totalLength : maxHeaderBytes);
    return AudioFileSample(
      headerBytes: Uint8List.fromList(bytes),
      totalLength: totalLength,
    );
  } finally {
    await handle.close();
  }
}
