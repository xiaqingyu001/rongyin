import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rongyin_app/profile/announcement_center_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('bulk read marks normal announcements but preserves important ones', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AnnouncementCenterPage()),
    );
    await tester.pumpAndSettle();

    expect(find.text('未读 3 · 重要 1'), findsOneWidget);
    await tester.tap(find.text('一键已读'));
    await tester.pumpAndSettle();

    expect(find.text('未读 1 · 重要 1'), findsOneWidget);
    expect(find.text('普通公告已全部标记为已读，仍有 1 条重要公告待确认。'), findsOneWidget);
  });

  testWidgets('important announcement requires explicit confirmation', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AnnouncementCenterPage()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('绒音公告中心（测试演示）'));
    await tester.pumpAndSettle();

    expect(find.text('我已阅读并确认'), findsOneWidget);
    expect(find.text('未读 3 · 重要 1'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('未读 3 · 重要 1'), findsOneWidget);

    await tester.tap(find.text('绒音公告中心（测试演示）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我已阅读并确认'));
    await tester.pumpAndSettle();

    expect(find.text('未读 3 · 重要 1'), findsNothing);
  });
}
