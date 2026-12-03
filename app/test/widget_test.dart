import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/main.dart';

void main() {
  testWidgets('RongYin shell starts and switches main sections', (tester) async {
    await tester.pumpWidget(const RongYinApp());
    expect(find.text('绒音 RongYin'), findsOneWidget);
    expect(find.text('让音乐，自由生长。'), findsOneWidget);

    await tester.tap(find.text('社区'));
    await tester.pumpAndSettle();
    expect(find.text('Furry 社区'), findsWidgets);

    await tester.tap(find.text('创作'));
    await tester.pumpAndSettle();
    expect(find.text('鼓机、Piano Roll、采样器和混音器将逐步接入 C++ 音频核心。'), findsOneWidget);
  });
}
