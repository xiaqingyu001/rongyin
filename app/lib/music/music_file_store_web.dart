// This file is selected only for Flutter Web by the conditional export in
// music_file_store.dart. Keep the legacy web DOM API isolated here until the
// IndexedDB implementation is migrated to package:web.
// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:html' as html;
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

const _databaseName = 'rongyin_music_library';
const _objectStoreName = 'audio_files';
const _locationPrefix = 'rongyin-idb://';

final Map<String, String> _objectUrls = <String, String>{};

String _validatedId(String id) {
  if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id)) {
    throw ArgumentError.value(id, 'id', 'Invalid music storage identifier');
  }
  return id;
}

String _mimeTypeFor(String name) {
  final ext = name.split('.').last.toLowerCase();
  return switch (ext) {
    'mp3' => 'audio/mpeg',
    'wav' => 'audio/wav',
    'ogg' => 'audio/ogg',
    'm4a' => 'audio/mp4',
    'aac' => 'audio/aac',
    'flac' => 'audio/flac',
    'opus' => 'audio/opus',
    'webm' => 'audio/webm',
    _ => 'application/octet-stream',
  };
}

Future<dynamic> _openDatabase() async {
  final factory = html.window.indexedDB;
  if (factory == null) {
    throw UnsupportedError('当前浏览器不支持 IndexedDB，无法保存本地音乐。');
  }
  final request = factory.open(
    _databaseName,
    version: 1,
    onUpgradeNeeded: (event) {
      final database = (event.target as dynamic).result;
      final names = database.objectStoreNames;
      if (!names.contains(_objectStoreName)) {
        database.createObjectStore(_objectStoreName);
      }
    },
  );
  await request.onSuccess.first;
  return request.result;
}

Future<String> saveAudioFile({
  required String id,
  required String name,
  String? sourcePath,
  Uint8List? bytes,
}) async {
  final safeId = _validatedId(id);
  if (bytes == null || bytes.isEmpty) {
    throw const FormatException('浏览器未提供音频数据，请重新选择文件。');
  }

  final database = await _openDatabase();
  try {
    final transaction = database.transaction([_objectStoreName], 'readwrite');
    final blob = html.Blob([bytes], _mimeTypeFor(name));
    final request = transaction.objectStore(_objectStoreName).put(blob, safeId);
    await request.onSuccess.first;
    return '$_locationPrefix$safeId';
  } catch (error) {
    throw StateError('浏览器本地音乐存储失败（可能是空间不足或存储权限受限）：$error');
  } finally {
    database.close();
  }
}

Future<String> resolveAudioFile({
  required String id,
  required String location,
}) async {
  if (!location.startsWith(_locationPrefix)) {
    // Preserve playback of libraries created by the earlier data-URI store.
    return location;
  }
  final safeId = _validatedId(location.substring(_locationPrefix.length));
  final cached = _objectUrls[safeId];
  if (cached != null) return cached;

  final database = await _openDatabase();
  try {
    final transaction = database.transaction([_objectStoreName], 'readonly');
    final request = transaction.objectStore(_objectStoreName).get(safeId);
    await request.onSuccess.first;
    final value = request.result;
    if (value == null || value is! html.Blob) {
      throw StateError('找不到这首歌曲的本地音频数据，可能已被浏览器清理。');
    }
    final objectUrl = html.Url.createObjectUrl(value);
    _objectUrls[safeId] = objectUrl;
    return objectUrl;
  } finally {
    database.close();
  }
}

Future<void> removeAudioFile(String id, String location) async {
  final safeId = _validatedId(id);
  final objectUrl = _objectUrls.remove(safeId);
  if (objectUrl != null) html.Url.revokeObjectUrl(objectUrl);

  final prefs = await SharedPreferences.getInstance();
  await prefs.remove('music_blob_$safeId');
  if (!location.startsWith(_locationPrefix)) return;
  final database = await _openDatabase();
  try {
    final transaction = database.transaction([_objectStoreName], 'readwrite');
    final request = transaction.objectStore(_objectStoreName).delete(safeId);
    await request.onSuccess.first;
  } finally {
    database.close();
  }
}
