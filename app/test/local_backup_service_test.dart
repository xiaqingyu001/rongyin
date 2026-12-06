import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/data/local_backup_service.dart';

class MemoryBackupKeyStore implements BackupKeyStore {
  List<int>? value;

  @override
  Future<List<int>?> readKey() async => value == null ? null : [...value!];

  @override
  Future<void> writeKey(List<int> key) async => value = [...key];
}

void main() {
  late Directory temporaryDirectory;
  late MemoryBackupKeyStore keyStore;

  setUp(() async {
    temporaryDirectory =
        await Directory.systemTemp.createTemp('rongyin-backup-test-');
    keyStore = MemoryBackupKeyStore();
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('backup is encrypted and restores supported account metadata', () async {
    final service = LocalBackupService(
      keyStore: keyStore,
      backupDirectory: temporaryDirectory,
    );
    const original = RongYinBackupData(
      accountId: 'test-account',
      profile: {'nickname': '测试用户'},
      community: {'level': 3, 'achievements': ['first-login']},
      settings: {'theme': 'dark'},
      playlistIds: ['playlist-1'],
      favoriteTrackIds: ['track-1', 'track-2'],
    );

    final archive = await service.createBackup(original);
    final rawArchive = await archive.readAsString();
    expect(rawArchive, contains('rongyin-encrypted-backup'));
    expect(rawArchive, isNot(contains('测试用户')));
    expect(rawArchive, isNot(contains('track-1')));

    final restored = await service.restoreBackup(archive);
    expect(restored.accountId, original.accountId);
    expect(restored.profile['nickname'], '测试用户');
    expect(restored.community['level'], 3);
    expect(restored.settings['theme'], 'dark');
    expect(restored.playlistIds, ['playlist-1']);
    expect(restored.favoriteTrackIds, ['track-1', 'track-2']);
  });

  test('restore does not silently generate a new key on another device', () async {
    final originalService = LocalBackupService(
      keyStore: keyStore,
      backupDirectory: temporaryDirectory,
    );
    final archive = await originalService.createBackup(
      const RongYinBackupData(accountId: 'test-account'),
    );

    final otherDeviceKeyStore = MemoryBackupKeyStore();
    final otherDeviceService = LocalBackupService(
      keyStore: otherDeviceKeyStore,
      backupDirectory: temporaryDirectory,
    );

    await expectLater(
      otherDeviceService.restoreBackup(archive),
      throwsA(isA<LocalBackupException>()),
    );
    expect(otherDeviceKeyStore.value, isNull);
    expect(await archive.exists(), isTrue);
  });

  test('backup archive never stores music file bytes or file paths', () async {
    const data = RongYinBackupData(
      accountId: 'test-account',
      playlistIds: ['playlist-1'],
      favoriteTrackIds: ['track-1'],
    );

    final json = jsonEncode(data.toJson());
    expect(json, contains('playlistIds'));
    expect(json, contains('favoriteTrackIds'));
    expect(json, isNot(contains('audioBytes')));
    expect(json, isNot(contains('filePath')));
    expect(json, isNot(contains('localPath')));
  });

  test('tampered archive fails closed without changing the source file', () async {
    final service = LocalBackupService(
      keyStore: keyStore,
      backupDirectory: temporaryDirectory,
    );
    final archive = await service.createBackup(
      const RongYinBackupData(accountId: 'test-account'),
    );
    final originalText = await archive.readAsString();
    final tampered = jsonDecode(originalText) as Map<String, dynamic>;
    tampered['cipherText'] = base64Encode([1, 2, 3, 4]);
    await archive.writeAsString(jsonEncode(tampered));

    await expectLater(
      service.restoreBackup(archive),
      throwsA(isA<LocalBackupException>()),
    );
    expect(await archive.exists(), isTrue);
  });

  test('only the configured number of historical archives is retained',
      () async {
    var tick = DateTime.utc(2026, 12, 6);
    final service = LocalBackupService(
      keyStore: keyStore,
      backupDirectory: temporaryDirectory,
      maxArchives: 2,
      clock: () {
        final current = tick;
        tick = tick.add(const Duration(seconds: 1));
        return current;
      },
    );

    for (var i = 0; i < 3; i++) {
      await service.createBackup(
        RongYinBackupData(accountId: 'test-account', settings: {'revision': i}),
      );
    }

    final files = await service.listBackups();
    expect(files, hasLength(2));
  });
}
