// ignore_for_file: avoid_relative_lib_imports
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../lib/community/rongyin_expression_picker.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows RongYin expression categories and returns a selected emoji', (tester) async {
    String? selected;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RongYinExpressionButton(onSelected: (value) => selected = value),
      ),
    ));

    await tester.tap(find.byTooltip('绒表情'));
    await tester.pumpAndSettle();

    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.text('绒表情'), findsOneWidget);
    expect(find.text('绒音 Emoji'), findsOneWidget);
    expect(find.text('颜文字'), findsOneWidget);
    expect(find.text('文字贴纸'), findsOneWidget);
    expect(find.text('我的创作'), findsOneWidget);

    await tester.tap(find.text('🐾'));
    await tester.pumpAndSettle();
    expect(selected, '🐾');
  });

  testWidgets('allows a user to create and reuse a local text sticker', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: RongYinExpressionButton(onSelected: _ignoreExpression),
      ),
    ));

    await tester.tap(find.byTooltip('绒表情'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的创作'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('制作文字表情'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '绒音冲鸭！');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('绒音冲鸭！'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('rongyin.expression.custom_text_stickers.v1'), ['绒音冲鸭！']);
  });

  testWidgets('shows original fluffy mascot stickers with captions', (tester) async {
    String? selected;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RongYinExpressionButton(onSelected: (value) => selected = value),
      ),
    ));
    await tester.tap(find.byTooltip('绒表情'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('文字贴纸'));
    await tester.pumpAndSettle();

    expect(find.text('好耶！'), findsOneWidget);
    expect(find.text('呜呜…'), findsOneWidget);
    await tester.tap(find.text('好耶！'));
    await tester.pumpAndSettle();
    expect(selected, '开心');
  });


  testWidgets('shows local image sticker workshop and import action', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: RongYinExpressionButton(onSelected: _ignoreExpression)),
    ));
    await tester.tap(find.byTooltip('绒表情'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('图片贴纸'));
    await tester.pumpAndSettle();

    expect(find.text('图片贴纸'), findsOneWidget);
    expect(find.text('从手机导入图片贴纸'), findsOneWidget);
    expect(find.textContaining('还没有图片贴纸'), findsOneWidget);
  });

}

void _ignoreExpression(String value) {}
