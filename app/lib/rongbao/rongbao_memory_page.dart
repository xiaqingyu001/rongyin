import 'package:material_ui/material_ui.dart';
import 'rongbao_memory_service.dart';

class RongbaoMemoryPage extends StatefulWidget {
  const RongbaoMemoryPage({super.key});
  @override
  State<RongbaoMemoryPage> createState() => _RongbaoMemoryPageState();
}

class _RongbaoMemoryPageState extends State<RongbaoMemoryPage> {
  final _store = RongbaoMemoryStore();
  List<RongbaoMemoryItem> _items = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _reload(); }

  Future<void> _reload() async {
    try {
      final items = await _store.load();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('读取长期记忆失败：$error')),
      );
    }
  }

  Future<void> _edit([RongbaoMemoryItem? old]) async {
    final controller = TextEditingController(text: old?.content ?? '');
    var category = old?.category ?? RongbaoMemoryCategory.preference;
    final result = await showDialog<RongbaoMemoryItem>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(old == null ? '添加长期记忆' : '编辑长期记忆'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('只保存你明确希望绒宝以后记住的内容。'),
            const SizedBox(height: 12),
            DropdownButtonFormField<RongbaoMemoryCategory>(
              initialValue: category,
              decoration: const InputDecoration(labelText: '记忆分类'),
              items: RongbaoMemoryCategory.values.map((e) => DropdownMenuItem(value: e, child: Text(e.label))).toList(),
              onChanged: (value) { if (value != null) setDialogState(() => category = value); },
            ),
            const SizedBox(height: 10),
            TextField(controller: controller, autofocus: true, minLines: 2, maxLines: 5, maxLength: RongbaoMemoryStore.maxContentLength,
              decoration: const InputDecoration(labelText: '记忆内容', hintText: '例如：绒音项目坚持无广告、不向用户收费。', border: OutlineInputBorder())),
            const Text('请勿保存密码、验证码、证件号码等敏感信息。', style: TextStyle(fontSize: 12)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('取消')),
            FilledButton(onPressed: () {
              final content = controller.text.trim();
              if (content.isEmpty) return;
              final now = DateTime.now();
              Navigator.pop(dialogContext, RongbaoMemoryItem(
                id: old?.id ?? now.microsecondsSinceEpoch.toString(), category: category, content: content,
                createdAt: old?.createdAt ?? now, updatedAt: now));
            }, child: const Text('保存')),
          ],
        ),
      ),
    );
    controller.dispose();
    if (result == null) return;
    try { await _store.save(result); await _reload(); }
    catch (error) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('保存失败：$error'))); }
  }

  Future<bool> _confirm(String title, String body, String action) async {
    return await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text(title), content: Text(body), actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
      ])) ?? false;
  }

  Future<void> _delete(RongbaoMemoryItem item) async {
    if (!await _confirm('删除这条记忆？', '绒宝后续对话将不再使用这条记忆。', '删除')) return;
    try {
      await _store.delete(item.id);
      await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('删除记忆失败：$error')),
        );
      }
    }
  }

  Future<void> _clearAll() async {
    if (!await _confirm('清空全部长期记忆？', '这不会删除聊天记录，但绒宝将不再使用已保存的长期记忆。此操作无法撤销。', '全部清空')) return;
    try {
      await _store.clear();
      await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('清空记忆失败：$error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('绒宝的长期记忆'), actions: [
      if (_items.isNotEmpty) IconButton(tooltip: '清空全部记忆', onPressed: _clearAll, icon: const Icon(Icons.delete_sweep_outlined)),
    ]),
    floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('添加记忆')),
    body: _loading ? const Center(child: CircularProgressIndicator()) : _items.isEmpty
      ? Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.psychology_outlined, size: 52), const SizedBox(height: 12),
          const Text('还没有长期记忆', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('你可以手动添加希望绒宝长期记住的偏好、项目决定或背景信息。', textAlign: TextAlign.center),
          const SizedBox(height: 14), OutlinedButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('添加第一条记忆')),
        ])))
      : ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
          const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('这里仅保存你主动添加的内容。记忆保存在本机，可随时编辑或删除；聊天记录不会自动变成长期记忆。'))),
          const SizedBox(height: 8),
          for (final item in _items) Card(child: ListTile(
            title: Text(item.content),
            subtitle: Text('${item.category.label} · 更新于 ${_date(item.updatedAt)}'),
            onTap: () => _edit(item),
            trailing: IconButton(tooltip: '删除记忆', onPressed: () => _delete(item), icon: const Icon(Icons.delete_outline)),
          )),
        ]),
  );

  String _date(DateTime value) {
    final d = value.toLocal();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
