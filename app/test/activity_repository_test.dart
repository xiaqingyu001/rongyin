import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rongyin_app/activity/activity_event.dart';
import 'package:rongyin_app/activity/activity_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ActivityEvent sample({String id = 'event-1', String title = '测试兽聚'}) => ActivityEvent(
    id: id,
    title: title,
    category: '兽聚',
    region: '中国大陆',
    city: '成都',
    venue: '待定',
    startAt: DateTime(2027, 1, 17, 10),
    endAt: DateTime(2027, 1, 17, 18),
    organizerName: '测试主办方',
    description: '仅用于本地草稿测试',
    coverImageBase64: 'dGVzdC1pbWFnZS1ieXRlcw==',
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('保存并读取本地活动草稿', () async {
    final repository = ActivityRepository();
    await repository.saveDraft(sample());
    final drafts = await repository.loadDrafts();
    expect(drafts, hasLength(1));
    expect(drafts.single.title, '测试兽聚');
    expect(drafts.single.city, '成都');
    expect(drafts.single.status, ActivityEventStatus.draft);
    expect(drafts.single.coverImageBase64, 'dGVzdC1pbWFnZS1ieXRlcw==');
  });

  test('同一 ID 保存时更新草稿而不是重复添加', () async {
    final repository = ActivityRepository();
    await repository.saveDraft(sample(title: '旧标题'));
    await repository.saveDraft(sample(title: '新标题'));
    final drafts = await repository.loadDrafts();
    expect(drafts, hasLength(1));
    expect(drafts.single.title, '新标题');
  });

  test('单条损坏记录不会阻断其他草稿读取', () async {
    final good = sample().toJson();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ActivityRepository.storageKey, jsonEncode([
      good,
      {'id': 'broken', 'title': '损坏记录'},
    ]));
    final drafts = await ActivityRepository().loadDrafts();
    expect(drafts, hasLength(1));
    expect(drafts.single.id, 'event-1');
  });

  test('旧版草稿缺少报名字段时仍可读取', () {
    final oldJson = sample().toJson()
      ..remove('registrationRules')
      ..remove('capacity')
      ..remove('registrationDeadline')
      ..remove('requirements')
      ..remove('contactInfo')
      ..remove('coverImageBase64');
    final restored = ActivityEvent.fromJson(oldJson);
    expect(restored.registrationRules, '');
    expect(restored.capacity, isNull);
    expect(restored.registrationDeadline, isNull);
    expect(restored.requirements, '');
    expect(restored.contactInfo, '');
    expect(restored.coverImageBase64, isNull);
  });

  test('报名字段可完整序列化并恢复', () {
    final event = ActivityEvent(
      id: 'event-registration',
      title: '报名字段测试',
      category: '兽聚',
      region: '中国大陆',
      city: '成都',
      venue: '测试场地',
      startAt: DateTime(2027, 1, 17, 10),
      endAt: DateTime(2027, 1, 17, 18),
      organizerName: '测试主办方',
      description: '介绍',
      registrationRules: '需提前报名',
      capacity: 80,
      registrationDeadline: DateTime(2027, 1, 15, 23, 59),
      requirements: '遵守现场秩序',
      contactInfo: '官方活动账号',
      coverImageBase64: 'dGVzdC1jb3Zlcg==',
    );
    final restored = ActivityEvent.fromJson(event.toJson());
    expect(restored.registrationRules, '需提前报名');
    expect(restored.capacity, 80);
    expect(restored.registrationDeadline, DateTime(2027, 1, 15, 23, 59));
    expect(restored.requirements, '遵守现场秩序');
    expect(restored.contactInfo, '官方活动账号');
    expect(restored.coverImageBase64, 'dGVzdC1jb3Zlcg==');
  });

  test('并发保存不同草稿不会互相覆盖', () async {
    final firstRepository = ActivityRepository();
    final secondRepository = ActivityRepository();
    await Future.wait([
      firstRepository.saveDraft(sample(id: 'event-a', title: '活动 A')),
      secondRepository.saveDraft(sample(id: 'event-b', title: '活动 B')),
      ActivityRepository().saveDraft(sample(id: 'event-c', title: '活动 C')),
    ]);
    final drafts = await ActivityRepository().loadDrafts();
    expect(
      drafts.map((event) => event.id).toSet(),
      {'event-a', 'event-b', 'event-c'},
    );
  });

  test('活动草稿备份可导出并导入', () async {
    final sourceRepository = ActivityRepository();
    await sourceRepository.saveDraft(sample(id: 'backup-1', title: '备份活动'));
    final backup = await sourceRepository.exportDraftsJson();

    SharedPreferences.setMockInitialValues({});
    final restoredRepository = ActivityRepository();
    expect(await restoredRepository.importDraftsJson(backup), 1);
    final restored = await restoredRepository.loadDrafts();
    expect(restored, hasLength(1));
    expect(restored.single.id, 'backup-1');
    expect(restored.single.title, '备份活动');
    expect(restored.single.status, ActivityEventStatus.draft);
  });

  test('导入备份按 ID 合并并更新同 ID 草稿', () async {
    final repository = ActivityRepository();
    await repository.saveDraft(sample(id: 'same-id', title: '旧内容'));
    final backup = jsonEncode({
      'schema': 'rongyin.activity-drafts',
      'schemaVersion': 1,
      'drafts': [sample(id: 'same-id', title: '新内容').toJson()],
    });

    expect(await repository.importDraftsJson(backup), 1);
    final drafts = await repository.loadDrafts();
    expect(drafts, hasLength(1));
    expect(drafts.single.title, '新内容');
  });

  test('拒绝不支持的活动备份格式', () async {
    expect(
      () => ActivityRepository().importDraftsJson('{"schema":"unknown"}'),
      throwsFormatException,
    );
  });

  test('导入时跳过损坏记录和非草稿状态', () async {
    final backup = jsonEncode({
      'schema': 'rongyin.activity-drafts',
      'schemaVersion': 1,
      'drafts': [
        sample(id: 'valid', title: '有效草稿').toJson(),
        {'id': 'broken'},
        {...sample(id: 'published').toJson(), 'status': 'published'},
      ],
    });
    final repository = ActivityRepository();
    expect(await repository.importDraftsJson(backup), 1);
    expect((await repository.loadDrafts()).map((event) => event.id), ['valid']);
  });

  test('删除草稿后列表为空', () async {
    final repository = ActivityRepository();
    await repository.saveDraft(sample());
    await repository.deleteDraft('event-1');
    expect(await repository.loadDrafts(), isEmpty);
  });
}
