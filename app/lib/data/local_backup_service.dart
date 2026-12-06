import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

/// Stores the encryption key in the platform secure credential store.
///
/// The key is deliberately not included in the backup archive.
abstract interface class BackupKeyStore {
  Future<List<int>?> readKey();
  Future<void> writeKey(List<int> key);
}

class FlutterSecureBackupKeyStore implements BackupKeyStore {
  FlutterSecureBackupKeyStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _keyName = 'rongyin.local_backup.aes256.key';
  final FlutterSecureStorage _storage;

  @override
  Future<List<int>?> readKey() async {
    final encoded = await _storage.read(key: _keyName);
    if (encoded == null) return null;
    try {
      return base64Decode(encoded);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> writeKey(List<int> key) =>
      _storage.write(key: _keyName, value: base64Encode(key));
}

/// Only account/profile/community/settings metadata is represented here.
/// Music audio files and cached scenery images are intentionally not fields.
class RongYinBackupData {
  const RongYinBackupData({
    required this.accountId,
    this.profile = const {},
    this.community = const {},
    this.settings = const {},
    this.playlistIds = const [],
    this.favoriteTrackIds = const [],
  });

  final String accountId;
  final Map<String, Object?> profile;
  final Map<String, Object?> community;
  final Map<String, Object?> settings;

  /// References only; never include audio bytes or local media file paths.
  final List<String> playlistIds;
  final List<String> favoriteTrackIds;

  Map<String, Object?> toJson() => {
        'accountId': accountId,
        'profile': profile,
        'community': community,
        'settings': settings,
        'musicMetadata': {
          'playlistIds': playlistIds,
          'favoriteTrackIds': favoriteTrackIds,
        },
      };

  factory RongYinBackupData.fromJson(Map<String, Object?> json) {
    final music = json['musicMetadata'] is Map
        ? Map<String, Object?>.from(json['musicMetadata'] as Map)
        : <String, Object?>{};
    return RongYinBackupData(
      accountId: json['accountId'] as String,
      profile: _objectMap(json['profile']),
      community: _objectMap(json['community']),
      settings: _objectMap(json['settings']),
      playlistIds: _stringList(music['playlistIds']),
      favoriteTrackIds: _stringList(music['favoriteTrackIds']),
    );
  }

  static Map<String, Object?> _objectMap(Object? value) =>
      value is Map ? Map<String, Object?>.from(value) : <String, Object?>{};

  static List<String> _stringList(Object? value) =>
      value is List ? value.whereType<String>().toList() : <String>[];
}

class LocalBackupException implements Exception {
  const LocalBackupException(this.message);
  final String message;

  @override
  String toString() => 'LocalBackupException: $message';
}

/// Encrypted, versioned local backup archive.
///
/// The default location is the app's private application-support directory.
/// A future system document-provider adapter can mirror these archives into
/// a user-selected folder without changing the archive format.
class LocalBackupService {
  LocalBackupService({
    BackupKeyStore? keyStore,
    Directory? backupDirectory,
    DateTime Function()? clock,
    int maxArchives = 5,
  })  : _keyStore = keyStore ?? FlutterSecureBackupKeyStore(),
        _backupDirectory = backupDirectory,
        _clock = clock ?? DateTime.now,
        _maxArchives = maxArchives;

  static const int schemaVersion = 1;
  static const String filePrefix = 'rongyin_backup_';

  final BackupKeyStore _keyStore;
  final Directory? _backupDirectory;
  final DateTime Function() _clock;
  final int _maxArchives;

  final AesGcm _cipher = AesGcm.with256bits();

  Future<Directory> _directory() async {
    final directory = _backupDirectory ??
        Directory('${(await getApplicationSupportDirectory()).path}'
            '${Platform.pathSeparator}RongYin'
            '${Platform.pathSeparator}Backups');
    await directory.create(recursive: true);
    return directory;
  }

  Future<List<int>> _encryptionKey() async {
    final existing = await _keyStore.readKey();
    if (existing != null) {
      if (existing.length != 32) {
        throw const LocalBackupException(
          '本地备份密钥异常，已停止写入以保护旧备份。',
        );
      }
      return existing;
    }

    final random = Random.secure();
    final generated = List<int>.generate(32, (_) => random.nextInt(256));
    await _keyStore.writeKey(generated);
    return generated;
  }

  Future<List<int>> _existingEncryptionKey() async {
    final existing = await _keyStore.readKey();
    if (existing == null) {
      throw const LocalBackupException(
        '此设备没有对应的备份密钥。为避免生成新密钥造成误导，已停止恢复。',
      );
    }
    if (existing.length != 32) {
      throw const LocalBackupException(
        '本地备份密钥异常，无法验证备份。',
      );
    }
    return existing;
  }

  Future<File> createBackup(RongYinBackupData data) async {
    if (data.accountId.trim().isEmpty) {
      throw const LocalBackupException('账号标识不能为空。');
    }

    final now = _clock().toUtc();
    final createdAt = now.toIso8601String();
    final aad = utf8.encode('rongyin-backup-v$schemaVersion:$createdAt');
    final nonce = List<int>.generate(12, (_) => Random.secure().nextInt(256));
    final secretBox = await _cipher.encrypt(
      utf8.encode(jsonEncode(data.toJson())),
      secretKey: SecretKey(await _encryptionKey()),
      nonce: nonce,
      aad: aad,
    );

    final archive = <String, Object?>{
      'format': 'rongyin-encrypted-backup',
      'schemaVersion': schemaVersion,
      'createdAt': createdAt,
      'nonce': base64Encode(secretBox.nonce),
      'cipherText': base64Encode(secretBox.cipherText),
      'mac': base64Encode(secretBox.mac.bytes),
    };

    final directory = await _directory();
    final stamp = now.microsecondsSinceEpoch;
    final target = File(
      '${directory.path}${Platform.pathSeparator}'
      '$filePrefix$stamp.json',
    );
    final temporary = File('${target.path}.tmp');
    await temporary.writeAsString(jsonEncode(archive), flush: true);
    final saved = await temporary.rename(target.path);
    await _pruneOldArchives(directory);
    return saved;
  }

  Future<RongYinBackupData> restoreBackup(File archiveFile) async {
    try {
      final archive = jsonDecode(await archiveFile.readAsString())
          as Map<String, dynamic>;
      if (archive['format'] != 'rongyin-encrypted-backup' ||
          archive['schemaVersion'] != schemaVersion) {
        throw const LocalBackupException('备份格式或版本不受支持。');
      }

      final createdAt = archive['createdAt'] as String;
      final aad = utf8.encode('rongyin-backup-v$schemaVersion:$createdAt');
      final box = SecretBox(
        base64Decode(archive['cipherText'] as String),
        nonce: base64Decode(archive['nonce'] as String),
        mac: Mac(base64Decode(archive['mac'] as String)),
      );
      final clearText = await _cipher.decrypt(
        box,
        secretKey: SecretKey(await _existingEncryptionKey()),
        aad: aad,
      );
      final payload =
          jsonDecode(utf8.decode(clearText)) as Map<String, Object?>;
      return RongYinBackupData.fromJson(payload);
    } on LocalBackupException {
      rethrow;
    } on Object {
      throw const LocalBackupException(
        '备份无法验证或解密失败；原始备份文件未被修改。',
      );
    }
  }

  Future<List<File>> listBackups() async {
    final directory = await _directory();
    final files = directory
        .listSync()
        .whereType<File>()
        .where((file) =>
            file.uri.pathSegments.last.startsWith(filePrefix) &&
            file.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  Future<void> _pruneOldArchives(Directory directory) async {
    if (_maxArchives < 1) return;
    final files = await listBackups();
    for (final file in files.skip(_maxArchives)) {
      await file.delete();
    }
  }
}
