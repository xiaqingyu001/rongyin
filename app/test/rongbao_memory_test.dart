import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rongyin_app/rongbao/rongbao_memory_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  RongbaoMemoryItem sample({String id = 'memory-1', String content = '绒音坚持无广告。'}) {
    final now = DateTime.utc(2026, 12, 18);
    return RongbaoMemoryItem(id: id, category: RongbaoMemoryCategory.project, content: content, createdAt: now, updatedAt: now);
  }

  group('Rongbao long-term memory', () {
    test('saves and reloads user-added memories', () async {
      final store = RongbaoMemoryStore();
      await store.save(sample());
      final items = await store.load();
      expect(items, hasLength(1));
      expect(items.single.content, '绒音坚持无广告。');
      expect(items.single.category, RongbaoMemoryCategory.project);
    });

    test('updates an existing item without duplicating it', () async {
      final store = RongbaoMemoryStore();
      await store.save(sample());
      await store.save(sample(content: '绒音不向用户收费。'));
      expect(await store.load(), hasLength(1));
      expect((await store.load()).single.content, '绒音不向用户收费。');
    });

    test('deletes one item and clears all items', () async {
      final store = RongbaoMemoryStore();
      await store.save(sample());
      await store.save(sample(id: 'memory-2', content: '使用自然中文交流。'));
      await store.delete('memory-1');
      expect((await store.load()).map((e) => e.id), ['memory-2']);
      await store.clear();
      expect(await store.load(), isEmpty);
    });

    test('rejects empty and oversized memory content', () async {
      final store = RongbaoMemoryStore();
      await expectLater(store.save(sample(content: '  ')), throwsArgumentError);
      await expectLater(store.save(sample(content: 'a' * 501)), throwsArgumentError);
    });

    test('builds a labeled context for the model prompt', () {
      final context = RongbaoMemoryStore().buildPromptContext([sample()]);
      expect(context, contains('[项目]'));
      expect(context, contains('绒音坚持无广告。'));
    });
  });
}
