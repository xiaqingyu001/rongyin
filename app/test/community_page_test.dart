import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rongyin_app/community/community_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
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

    await tester.enterText(find.byType(TextField), '测试一条社区动态');
    await tester.tap(find.text('发布'));
    await tester.pumpAndSettle();

    expect(find.text('测试一条社区动态'), findsOneWidget);
    expect(find.text('本机用户'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('rongyin.community.local_posts.v1'),
      contains('测试一条社区动态'),
    );
  });

  testWidgets('community detail supports comment create/delete and post deletion', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CommunityPage())),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '互动测试动态');
    await tester.tap(find.text('发布'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('喜欢 0'));
    await tester.pumpAndSettle();
    expect(find.text('喜欢 1'), findsOneWidget);

    await tester.tap(find.text('互动测试动态'));
    await tester.pumpAndSettle();
    expect(find.text('动态详情'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '友善评论');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('发布评论'));
    await tester.tap(find.byTooltip('发布评论'));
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
