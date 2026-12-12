// ignore_for_file: avoid_relative_lib_imports
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../lib/community/private_messages_preview_page.dart';

void main() {
  testWidgets('shows local preview notice and opens a sample conversation', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivateMessagesPreviewPage()));

    expect(find.text('绒音私信'), findsOneWidget);
    expect(find.textContaining('不会到达其他用户'), findsOneWidget);

    await tester.tap(find.text('绒音小伙伴'));
    await tester.pumpAndSettle();

    expect(find.text('本地交互预览'), findsOneWidget);
    expect(find.textContaining('不会发送或保存到服务器'), findsOneWidget);
  });

  testWidgets('adds a message only to the local preview conversation', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivateMessagesPreviewPage()));
    await tester.tap(find.text('绒音小伙伴'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '这是一条本地演示消息');
    await tester.tap(find.byTooltip('添加到本地演示'));
    await tester.pumpAndSettle();

    expect(find.text('这是一条本地演示消息'), findsOneWidget);
  });

  testWidgets('privacy controls default to stricter settings', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivateMessagesPreviewPage()));
    await tester.tap(find.byTooltip('隐私设置'));
    await tester.pumpAndSettle();

    expect(find.text('允许陌生人直接私信'), findsOneWidget);
    expect(find.text('启用消息请求箱'), findsOneWidget);
    expect(find.text('向他人显示在线状态'), findsOneWidget);
    final switches = tester.widgetList<SwitchListTile>(find.byType(SwitchListTile)).toList();
    expect(switches[0].value, isFalse);
    expect(switches[1].value, isTrue);
    expect(switches[2].value, isFalse);
  });
}
