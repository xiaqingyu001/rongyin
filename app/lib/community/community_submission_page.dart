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
  static Future<List<LocalCommunitySubmission>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List<dynamic>).map((e) => LocalCommunitySubmission.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) { return []; }
  }
  static Future<void> save(List<LocalCommunitySubmission> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(items.map((e) => e.toJson()).toList()));
  }
  static Future<void> upsert(LocalCommunitySubmission item) async {
    final items = await load();
    final index = items.indexWhere((e) => e.id == item.id);
    if (index < 0) { items.insert(0, item); } else { items[index] = item; }
    await save(items);
  }
  static Future<void> remove(String id) async {
    final items = await load();
    items.removeWhere((e) => e.id == id);
    await save(items);
  }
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

class CommunitySubmissionCenterPage extends StatefulWidget {
  const CommunitySubmissionCenterPage({super.key, required this.onEditDraft});
  final ValueChanged<LocalCommunitySubmission> onEditDraft;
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
          ...drafts.map((item) => _SubmissionTile(item: item, actionLabel: '继续编辑', onAction: () { widget.onEditDraft(item); Navigator.pop(context); }, onDelete: () => _delete(item.id))),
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
