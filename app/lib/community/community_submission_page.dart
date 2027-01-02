import 'dart:async';
// ignore_for_file: prefer_interpolation_to_compose_strings
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../music/music_submission_page.dart';

enum LocalSubmissionStatus { draft, pendingNetwork, reviewing, approved, rejected, uploadFailed, withdrawn }

class LocalCommunitySubmission {
  const LocalCommunitySubmission({required this.id, required this.content, required this.updatedAt, required this.status, this.reason = ''});
  final String id;
  final String content;
  final int updatedAt;
  final LocalSubmissionStatus status;
  final String reason;
  LocalCommunitySubmission copyWith({String? content, int? updatedAt, LocalSubmissionStatus? status, String? reason}) =>
    LocalCommunitySubmission(id: id, content: content ?? this.content, updatedAt: updatedAt ?? this.updatedAt, status: status ?? this.status, reason: reason ?? this.reason);
  Map<String, dynamic> toJson() => {'id': id, 'content': content, 'updatedAt': updatedAt, 'status': status.name, 'reason': reason, 'schemaVersion': 1};
  factory LocalCommunitySubmission.fromJson(Map<String, dynamic> json) {
    final name = json['status'] as String? ?? 'draft';
    return LocalCommunitySubmission(
      id: json['id'] as String,
      content: json['content'] as String? ?? '',
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      status: LocalSubmissionStatus.values.firstWhere((v) => v.name == name, orElse: () => LocalSubmissionStatus.draft),
      reason: json['reason'] as String? ?? '',
    );
  }
}

class CommunitySubmissionStore {
  static const _key = 'rongyin.community.submissions.v1';
  static Future<void> _writeQueue = Future<void>.value();

  static Future<T> _serializeWrite<T>(Future<T> Function() operation) async {
    final previous = _writeQueue;
    final completer = Completer<void>();
    _writeQueue = completer.future;
    await previous;
    try {
      return await operation();
    } finally {
      completer.complete();
    }
  }

  static Future<List<LocalCommunitySubmission>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final items = <LocalCommunitySubmission>[];
      for (final entry in decoded) {
        if (entry is! Map) continue;
        try {
          final item = LocalCommunitySubmission.fromJson(
            Map<String, dynamic>.from(entry),
          );
          if (item.id.trim().isNotEmpty && item.content.trim().isNotEmpty) {
            items.add(item);
          }
        } catch (_) {
          // Ignore a damaged item without losing other local submissions.
        }
      }
      return items;
    } catch (_) {
      return [];
    }
  }

  static Future<void> _writeItems(
    List<LocalCommunitySubmission> items,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      _key,
      jsonEncode(items.map((item) => item.toJson()).toList()),
    );
    if (!saved) throw StateError('系统未确认社区投稿记录保存成功。');
  }

  static Future<void> save(List<LocalCommunitySubmission> items) =>
      _serializeWrite(() => _writeItems(items));

  static Future<void> upsert(LocalCommunitySubmission item) {
    if (item.id.trim().isEmpty || item.content.trim().isEmpty) {
      throw ArgumentError('投稿记录必须包含 ID 和正文。');
    }
    return _serializeWrite(() async {
      final items = await load();
      final index = items.indexWhere((entry) => entry.id == item.id);
      if (index < 0) {
        items.insert(0, item);
      } else {
        items[index] = item;
      }
      await _writeItems(items);
    });
  }

  static Future<void> remove(String id) => _serializeWrite(() async {
    final items = await load();
    items.removeWhere((item) => item.id == id);
    await _writeItems(items);
  });
}

String submissionStatusLabel(LocalSubmissionStatus status) {
  switch (status) {
    case LocalSubmissionStatus.draft: return '草稿';
    case LocalSubmissionStatus.pendingNetwork: return '待联网提交';
    case LocalSubmissionStatus.reviewing: return '审核中';
    case LocalSubmissionStatus.approved: return '审核通过';
    case LocalSubmissionStatus.rejected: return '审核驳回';
    case LocalSubmissionStatus.uploadFailed: return '上传失败';
    case LocalSubmissionStatus.withdrawn: return '已撤回';
  }
}

class CommunityComposePage extends StatefulWidget {
  const CommunityComposePage({this.initialContent, this.draftId, super.key});

  final String? initialContent;
  final String? draftId;

  @override
  State<CommunityComposePage> createState() => _CommunityComposePageState();
}

class _CommunityComposePageState extends State<CommunityComposePage> {
  late final TextEditingController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialContent ?? '');
  }

  String get _submissionId => widget.draftId ??
      DateTime.now().microsecondsSinceEpoch.toString();

  Future<void> _saveDraft() async {
    final content = _controller.text.trim();
    if (content.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await CommunitySubmissionStore.upsert(LocalCommunitySubmission(
        id: _submissionId,
        content: content,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
        status: LocalSubmissionStatus.draft,
      ));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已保存到本地草稿箱。')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('草稿保存失败：$error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _submit() async {
    final content = _controller.text.trim();
    if (content.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await CommunitySubmissionStore.upsert(LocalCommunitySubmission(
        id: _submissionId,
        content: content,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
        status: LocalSubmissionStatus.pendingNetwork,
      ));
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('投稿暂存失败，请重试：$error')),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('发布帖子')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('分享此刻', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _controller,
                    autofocus: true,
                    minLines: 7,
                    maxLines: 14,
                    maxLength: 1200,
                    decoration: const InputDecoration(
                      hintText: '今天有什么想分享的？可以写 Today、打卡、创作或生活动态……',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.image_outlined, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '图片发布将在媒体存储接入后开放。',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.48),
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Text('当前为本地预览阶段。保存草稿和提交内容只会保存在本机；提交后进入待联网队列，尚未上传服务器，也不会公开展示。'),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : _saveDraft,
                  child: const Text('保存草稿'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('提交帖子'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class CommunitySubmissionCenterPage extends StatefulWidget {
  const CommunitySubmissionCenterPage({super.key, required this.onEditDraft});
  final Future<void> Function(LocalCommunitySubmission) onEditDraft;
  @override
  State<CommunitySubmissionCenterPage> createState() => _CommunitySubmissionCenterPageState();
}

class _CommunitySubmissionCenterPageState extends State<CommunitySubmissionCenterPage> {
  List<LocalCommunitySubmission> _items = [];
  bool _loading = true;
  @override
  void initState() { super.initState(); _reload(); }
  Future<void> _reload() async {
    final items = await CommunitySubmissionStore.load();
    if (!mounted) return;
    setState(() { _items = items..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)); _loading = false; });
  }
  Future<void> _delete(String id) async { await CommunitySubmissionStore.remove(id); await _reload(); }
  Future<void> _withdraw(LocalCommunitySubmission item) async {
    await CommunitySubmissionStore.upsert(item.copyWith(status: LocalSubmissionStatus.withdrawn, updatedAt: DateTime.now().millisecondsSinceEpoch));
    await _reload();
  }
  @override
  Widget build(BuildContext context) {
    final drafts = _items.where((e) => e.status == LocalSubmissionStatus.draft).toList();
    final submissions = _items.where((e) => e.status != LocalSubmissionStatus.draft).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('草稿箱与投稿记录')),
      body: _loading ? const Center(child: CircularProgressIndicator()) : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.music_note_rounded)),
            title: const Text('音乐作品投稿'),
            subtitle: const Text('音乐草稿、音频、封面与创作工程'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const MusicSubmissionPage())),
          )),
          const SizedBox(height: 12),
          Text('社区草稿箱（' + drafts.length.toString() + '）', style: Theme.of(context).textTheme.titleMedium),
          if (drafts.isEmpty) const _SubmissionEmpty('还没有草稿，编辑中的内容可以保存到这里。'),
          ...drafts.map((item) => _SubmissionTile(item: item, actionLabel: '继续编辑', onAction: () async { await widget.onEditDraft(item); if (!mounted) return; Navigator.of(this.context).pop(); }, onDelete: () => _delete(item.id))),
          const SizedBox(height: 20),
          Text('投稿记录（' + submissions.length.toString() + '）', style: Theme.of(context).textTheme.titleMedium),
          if (submissions.isEmpty) const _SubmissionEmpty('提交审核后的内容会显示在这里。'),
          ...submissions.map((item) => _SubmissionTile(
            item: item,
            actionLabel: item.status == LocalSubmissionStatus.pendingNetwork ? '撤回投稿' : '查看状态',
            onAction: item.status == LocalSubmissionStatus.pendingNetwork ? () => _withdraw(item) : null,
            onDelete: item.status == LocalSubmissionStatus.withdrawn ? () => _delete(item.id) : null,
          )),
          const SizedBox(height: 12),
          const Text('当前为本地模式。「待联网提交」表示作品只保存在本机，尚未上传服务器，也尚未进入真实审核。', style: TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

class _SubmissionTile extends StatelessWidget {
  const _SubmissionTile({required this.item, required this.actionLabel, this.onAction, this.onDelete});
  final LocalCommunitySubmission item;
  final String actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDelete;
  @override
  Widget build(BuildContext context) {
    final date = DateTime.fromMillisecondsSinceEpoch(item.updatedAt);
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.content, maxLines: 3, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 8),
          Row(children: [
            Chip(label: Text(submissionStatusLabel(item.status))),
            const Spacer(),
            Text(date.month.toString() + '/' + date.day.toString(), style: Theme.of(context).textTheme.labelSmall),
          ]),
          if (item.reason.isNotEmpty) Text('原因：' + item.reason),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (onDelete != null) TextButton(onPressed: onDelete, child: const Text('删除')),
            if (onAction != null) FilledButton.tonal(onPressed: onAction, child: Text(actionLabel)),
          ]),
        ]),
      ),
    );
  }
}

class _SubmissionEmpty extends StatelessWidget {
  const _SubmissionEmpty(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(message, style: Theme.of(context).textTheme.bodySmall));
}
