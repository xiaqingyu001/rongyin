import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rongyin_app/community/community_page.dart';
import 'package:rongyin_app/community/community_submission_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('concurrent community submissions are all preserved', () async {
    await Future.wait([
      CommunitySubmissionStore.upsert(LocalCommunitySubmission(
        id: 'post-a',
        content: '动态 A',
        updatedAt: 1,
        status: LocalSubmissionStatus.draft,
      )),
      CommunitySubmissionStore.upsert(LocalCommunitySubmission(
        id: 'post-b',
        content: '动态 B',
        updatedAt: 2,
        status: LocalSubmissionStatus.pendingNetwork,
      )),
      CommunitySubmissionStore.upsert(LocalCommunitySubmission(
        id: 'post-c',
        content: '动态 C',
        updatedAt: 3,
        status: LocalSubmissionStatus.draft,
      )),
    ]);

    final items = await CommunitySubmissionStore.load();
    expect(items.map((item) => item.id).toSet(), {'post-a', 'post-b', 'post-c'});
  });

  test('upserting an existing community submission does not duplicate it', () async {
    await CommunitySubmissionStore.upsert(const LocalCommunitySubmission(
      id: 'same-post',
      content: '旧内容',
      updatedAt: 1,
      status: LocalSubmissionStatus.draft,
    ));
    await CommunitySubmissionStore.upsert(const LocalCommunitySubmission(
      id: 'same-post',
      content: '新内容',
      updatedAt: 2,
      status: LocalSubmissionStatus.draft,
    ));

    final items = await CommunitySubmissionStore.load();
    expect(items, hasLength(1));
    expect(items.single.content, '新内容');
  });

  testWidgets('community supports local text posts and clearly labels local-only data',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CommunityPage())),
    );
    await tester.pumpAndSettle();

    expect(find.text('绒音社区'), findsOneWidget);
    expect(find.textContaining('本地预览阶段'), findsOneWidget);

    await tester.tap(find.text('发布帖子'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '测试一条社区投稿');
    await tester.tap(find.text('提交帖子'));
    await tester.pumpAndSettle();

    expect(find.byType(CommunityPage), findsOneWidget);
    expect(find.text('发布帖子'), findsNothing);

    final submissions = await CommunitySubmissionStore.load();
    expect(submissions, hasLength(1));
    expect(submissions.single.content, '测试一条社区投稿');
    expect(submissions.single.status, LocalSubmissionStatus.pendingNetwork);
  });

  testWidgets('community detail supports comment create/delete and post deletion', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'rongyin.community.local_posts.v1': jsonEncode([
        {
          'id': 'test-post',
          'content': '互动测试动态',
          'createdAt': 1000,
          'likes': 0,
          'liked': false,
          'comments': <String>[],
        },
      ]),
    });

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CommunityPage())),
    );
    await tester.pumpAndSettle();

    expect(find.text('互动测试动态'), findsOneWidget);
    await tester.tap(find.text('喜欢 0'));
    await tester.pumpAndSettle();
    expect(find.text('喜欢 1'), findsOneWidget);

    await tester.tap(find.text('互动测试动态'));
    await tester.pumpAndSettle();
    expect(find.text('动态详情'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '友善评论');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    expect(find.text('友善评论'), findsOneWidget);
    expect(find.text('评论 1'), findsOneWidget);

    await tester.tap(find.byTooltip('删除评论 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();
    expect(find.text('友善评论'), findsNothing);
    expect(find.text('评论 0'), findsOneWidget);

    final prefsAfterCommentDelete = await SharedPreferences.getInstance();
    expect(
      prefsAfterCommentDelete.getString('rongyin.community.local_posts.v1'),
      isNot(contains('友善评论')),
    );

    await tester.tap(find.byTooltip('删除动态'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();
    expect(find.text('动态详情'), findsNothing);
    expect(find.text('互动测试动态'), findsNothing);

    final prefsAfterPostDelete = await SharedPreferences.getInstance();
    expect(
      prefsAfterPostDelete.getString('rongyin.community.local_posts.v1'),
      isNot(contains('互动测试动态')),
    );
  });
}
