import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../lib/activity/activity_event.dart';
import '../lib/activity/activity_repository.dart';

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

  test('删除草稿后列表为空', () async {
    final repository = ActivityRepository();
    await repository.saveDraft(sample());
    await repository.deleteDraft('event-1');
    expect(await repository.loadDrafts(), isEmpty);
  });
}
