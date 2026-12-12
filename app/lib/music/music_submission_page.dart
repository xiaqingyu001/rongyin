// ignore_for_file: prefer_interpolation_to_compose_strings
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'music_file_store.dart';

enum MusicSubmissionStatus { draft, pendingNetwork, reviewing, approved, rejected, uploadFailed, withdrawn }

class LocalMusicSubmission {
  const LocalMusicSubmission({
    required this.id,
    required this.title,
    required this.artist,
    required this.description,
    required this.lyrics,
    required this.rights,
    required this.audioName,
    required this.audioLocation,
    required this.audioStorageId,
    required this.audioSize,
    required this.updatedAt,
    required this.status,
    this.reason = '',
  });

  final String id;
  final String title;
  final String artist;
  final String description;
  final String lyrics;
  final String rights;
  final String audioName;
  final String audioLocation;
  final String audioStorageId;
  final int audioSize;
  final int updatedAt;
  final MusicSubmissionStatus status;
  final String reason;

  LocalMusicSubmission copyWith({
    String? title,
    String? artist,
    String? description,
    String? lyrics,
    String? rights,
    String? audioName,
    String? audioLocation,
    String? audioStorageId,
    int? audioSize,
    int? updatedAt,
    MusicSubmissionStatus? status,
    String? reason,
  }) => LocalMusicSubmission(
    id: id,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    description: description ?? this.description,
    lyrics: lyrics ?? this.lyrics,
    rights: rights ?? this.rights,
    audioName: audioName ?? this.audioName,
    audioLocation: audioLocation ?? this.audioLocation,
    audioStorageId: audioStorageId ?? this.audioStorageId,
    audioSize: audioSize ?? this.audioSize,
    updatedAt: updatedAt ?? this.updatedAt,
    status: status ?? this.status,
    reason: reason ?? this.reason,
  );

  Map<String, dynamic> toJson() => {
    'schemaVersion': 1,
    'id': id,
    'title': title,
    'artist': artist,
    'description': description,
    'lyrics': lyrics,
    'rights': rights,
    'audioName': audioName,
    'audioLocation': audioLocation,
    'audioStorageId': audioStorageId,
    'audioSize': audioSize,
    'updatedAt': updatedAt,
    'status': status.name,
    'reason': reason,
  };

  factory LocalMusicSubmission.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String? ?? 'draft';
    return LocalMusicSubmission(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      artist: json['artist'] as String? ?? '',
      description: json['description'] as String? ?? '',
      lyrics: json['lyrics'] as String? ?? '',
      rights: json['rights'] as String? ?? '原创',
      audioName: json['audioName'] as String? ?? '',
      audioLocation: json['audioLocation'] as String? ?? '',
      audioStorageId: json['audioStorageId'] as String? ?? ('submission_' + (json['id'] as String? ?? '')),
      audioSize: (json['audioSize'] as num?)?.toInt() ?? 0,
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      status: MusicSubmissionStatus.values.firstWhere(
        (value) => value.name == statusName,
        orElse: () => MusicSubmissionStatus.draft,
      ),
      reason: json['reason'] as String? ?? '',
    );
  }
}

class MusicSubmissionStore {
  static const _key = 'rongyin.music.submissions.v1';

  static Future<List<LocalMusicSubmission>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((item) => LocalMusicSubmission.fromJson(
                Map<String, dynamic>.from(item as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<LocalMusicSubmission> items) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(
      _key, jsonEncode(items.map((item) => item.toJson()).toList()));
    if (!ok) throw StateError('音乐投稿记录保存失败');
  }

  static Future<void> upsert(LocalMusicSubmission item) async {
    final items = await load();
    final index = items.indexWhere((value) => value.id == item.id);
    if (index < 0) {
      items.insert(0, item);
    } else {
      items[index] = item;
    }
    await save(items);
  }

  static Future<void> remove(String id) async {
    final items = await load();
    items.removeWhere((item) => item.id == id);
    await save(items);
  }
}

String musicSubmissionStatusLabel(MusicSubmissionStatus status) => switch (status) {
  MusicSubmissionStatus.draft => '草稿',
  MusicSubmissionStatus.pendingNetwork => '待联网提交',
  MusicSubmissionStatus.reviewing => '审核中',
  MusicSubmissionStatus.approved => '审核通过',
  MusicSubmissionStatus.rejected => '审核驳回',
  MusicSubmissionStatus.uploadFailed => '上传失败',
  MusicSubmissionStatus.withdrawn => '已撤回',
};

class MusicSubmissionPage extends StatefulWidget {
  const MusicSubmissionPage({super.key});

  @override
  State<MusicSubmissionPage> createState() => _MusicSubmissionPageState();
}

class _MusicSubmissionPageState extends State<MusicSubmissionPage> {
  final _title = TextEditingController();
  final _artist = TextEditingController();
  final _description = TextEditingController();
  final _lyrics = TextEditingController();
  final List<LocalMusicSubmission> _items = [];
  bool _loading = true;
  bool _picking = false;
  String _rights = '原创';
  String? _editingId;
  String? _audioName;
  String? _audioLocation;
  String? _audioStorageId;
  int _audioSize = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final items = await MusicSubmissionStore.load();
    if (!mounted) return;
    setState(() {
      _items
        ..clear()
        ..addAll(items..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)));
      _loading = false;
    });
  }

  Future<void> _pickAudio() async {
    if (_picking) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
        withData: kIsWeb,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      if (file.size <= 0) throw StateError('所选音频文件为空。');
      if (file.size > 200 * 1024 * 1024) {
        throw StateError('单个投稿音频暂不能超过 200 MB。');
      }
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      final storageId = 'submission_$id';
      final location = await saveAudioFile(
        id: storageId,
        name: file.name,
        sourcePath: file.path,
        bytes: file.bytes,
      );
      if (!mounted) return;
      setState(() {
        _audioName = file.name;
        _audioLocation = location;
        _audioStorageId = storageId;
        _audioSize = file.size;
      });
    } catch (error) {
      if (mounted) setState(() => _error = '音频读取失败：$error');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save({required bool submit}) async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = '请先填写歌曲名称。');
      return;
    }
    if (_audioName == null || _audioLocation == null) {
      setState(() => _error = '请先选择要投稿的音频文件。');
      return;
    }
    final oldIndex = _editingId == null ? -1 : _items.indexWhere((item) => item.id == _editingId);
    final old = oldIndex < 0 ? null : _items[oldIndex];
    final item = LocalMusicSubmission(
      id: _editingId ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      artist: _artist.text.trim(),
      description: _description.text.trim(),
      lyrics: _lyrics.text,
      rights: _rights,
      audioName: _audioName!,
      audioLocation: _audioLocation!,
      audioStorageId: _audioStorageId!,
      audioSize: _audioSize,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
      status: submit ? MusicSubmissionStatus.pendingNetwork : MusicSubmissionStatus.draft,
      reason: '',
    );
    try {
      await MusicSubmissionStore.upsert(item);
      if (old != null && old.audioStorageId != item.audioStorageId) {
        await removeAudioFile(old.audioStorageId, old.audioLocation);
      }
      await _reload();
      if (!mounted) return;
      _clearEditor();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(submit
          ? '已加入待联网提交队列；音频尚未上传服务器，也未开始真实审核。'
          : '音乐作品及音频已保存到本机草稿箱。'),
      ));
    } catch (error) {
      if (mounted) setState(() => _error = '保存失败：$error');
    }
  }

  void _edit(LocalMusicSubmission item) {
    setState(() {
      _editingId = item.id;
      _title.text = item.title;
      _artist.text = item.artist;
      _description.text = item.description;
      _lyrics.text = item.lyrics;
      _rights = item.rights;
      _audioName = item.audioName;
      _audioLocation = item.audioLocation;
      _audioStorageId = item.audioStorageId;
      _audioSize = item.audioSize;
      _error = null;
    });
  }

  void _clearEditor() {
    setState(() {
      _editingId = null;
      _title.clear();
      _artist.clear();
      _description.clear();
      _lyrics.clear();
      _rights = '原创';
      _audioName = null;
      _audioLocation = null;
      _audioStorageId = null;
      _audioSize = 0;
      _error = null;
    });
  }

  Future<void> _delete(LocalMusicSubmission item) async {
    await MusicSubmissionStore.remove(item.id);
    await removeAudioFile(item.audioStorageId, item.audioLocation);
    if (_editingId == item.id) _clearEditor();
    await _reload();
  }

  Future<void> _withdraw(LocalMusicSubmission item) async {
    await MusicSubmissionStore.upsert(item.copyWith(
      status: MusicSubmissionStatus.withdrawn,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
    await _reload();
  }

  String _sizeLabel(int bytes) => bytes < 1024 * 1024
      ? '${(bytes / 1024).toStringAsFixed(1)} KB'
      : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  void dispose() {
    _title.dispose();
    _artist.dispose();
    _description.dispose();
    _lyrics.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final drafts = _items.where((item) => item.status == MusicSubmissionStatus.draft).toList();
    final submissions = _items.where((item) => item.status != MusicSubmissionStatus.draft).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('音乐创作与投稿')),
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_editingId == null ? '新建音乐投稿' : '编辑音乐草稿',
                    style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  TextField(controller: _title, maxLength: 80,
                    decoration: const InputDecoration(labelText: '歌曲名称', border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  TextField(controller: _artist, maxLength: 80,
                    decoration: const InputDecoration(labelText: '创作者 / 演唱者', border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  TextField(controller: _description, maxLines: 3, maxLength: 1000,
                    decoration: const InputDecoration(labelText: '作品介绍（选填）', border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  TextField(controller: _lyrics, maxLines: 6, maxLength: 12000,
                    decoration: const InputDecoration(labelText: '歌词（选填，暂不支持逐字时间轴）', alignLabelWithHint: true, border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _rights,
                    decoration: const InputDecoration(labelText: '作品权利声明', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: '原创', child: Text('原创作品')),
                      DropdownMenuItem(value: '已获授权', child: Text('已获得必要授权')),
                      DropdownMenuItem(value: '合作创作', child: Text('合作创作（已取得相关同意）')),
                    ],
                    onChanged: (value) => setState(() => _rights = value ?? '原创'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _picking ? null : _pickAudio,
                    icon: _picking
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.audio_file_outlined),
                    label: Text(_picking ? '正在读取音频…' : (_audioName == null ? '选择音频文件' : '更换音频文件')),
                  ),
                  if (_audioName != null) Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('已选：$_audioName（${_sizeLabel(_audioSize)}）',
                      style: Theme.of(context).textTheme.bodySmall),
                  ),
                  if (_error != null) Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton(onPressed: () => _save(submit: false), child: const Text('保存草稿')),
                    FilledButton.icon(
                      onPressed: () => _save(submit: true),
                      icon: const Icon(Icons.send_outlined),
                      label: const Text('提交审核'),
                    ),
                    if (_editingId != null) TextButton(onPressed: _clearEditor, child: const Text('取消编辑')),
                  ]),
                  const SizedBox(height: 8),
                  Text('本地阶段会把音频复制到绒音应用私有目录。提交后只进入待联网队列，不会公开，也不代表已经开始审核。',
                    style: Theme.of(context).textTheme.bodySmall),
                ]),
              )),
              const SizedBox(height: 18),
              Text('音乐草稿箱（${drafts.length}）', style: Theme.of(context).textTheme.titleMedium),
              if (drafts.isEmpty) const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('还没有音乐草稿。'),
              ),
              ...drafts.map((item) => _MusicSubmissionTile(
                item: item,
                onEdit: () => _edit(item),
                onDelete: () => _delete(item),
              )),
              const SizedBox(height: 18),
              Text('音乐投稿记录（${submissions.length}）', style: Theme.of(context).textTheme.titleMedium),
              if (submissions.isEmpty) const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('提交的音乐作品会显示在这里。'),
              ),
              ...submissions.map((item) => _MusicSubmissionTile(
                item: item,
                onEdit: item.status == MusicSubmissionStatus.rejected ? () => _edit(item) : null,
                onWithdraw: item.status == MusicSubmissionStatus.pendingNetwork ? () => _withdraw(item) : null,
                onDelete: item.status == MusicSubmissionStatus.withdrawn ? () => _delete(item) : null,
              )),
            ],
          ),
    );
  }
}

class _MusicSubmissionTile extends StatelessWidget {
  const _MusicSubmissionTile({
    required this.item,
    this.onEdit,
    this.onWithdraw,
    this.onDelete,
  });

  final LocalMusicSubmission item;
  final VoidCallback? onEdit;
  final VoidCallback? onWithdraw;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final date = DateTime.fromMillisecondsSinceEpoch(item.updatedAt);
    final status = musicSubmissionStatusLabel(item.status);
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.music_note)),
        title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${item.artist.isEmpty ? '未填写创作者' : item.artist} · ${item.audioName}\n$status · ${date.month}/${date.day}'),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') onEdit?.call();
            if (value == 'withdraw') onWithdraw?.call();
            if (value == 'delete') onDelete?.call();
          },
          itemBuilder: (_) => [
            if (onEdit != null) const PopupMenuItem(value: 'edit', child: Text('编辑作品')),
            if (onWithdraw != null) const PopupMenuItem(value: 'withdraw', child: Text('撤回投稿')),
            if (onDelete != null) const PopupMenuItem(value: 'delete', child: Text('删除记录')),
          ],
        ),
      ),
    );
  }
}
