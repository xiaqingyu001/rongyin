// ignore_for_file: prefer_interpolation_to_compose_strings
import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_session/audio_session.dart';
import 'package:audio_service/audio_service.dart' show MediaItem;
import 'package:shared_preferences/shared_preferences.dart';

import '../easter_egg/official_easter_egg.dart';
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
    this.coverName = '', this.coverLocation = '', this.coverStorageId = '', this.coverSize = 0,
    this.projectName = '', this.projectLocation = '', this.projectStorageId = '', this.projectSize = 0,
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
  final String coverName, coverLocation, coverStorageId;
  final int coverSize;
  final String projectName, projectLocation, projectStorageId;
  final int projectSize;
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
    String? coverName, String? coverLocation, String? coverStorageId, int? coverSize,
    String? projectName, String? projectLocation, String? projectStorageId, int? projectSize,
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
    coverName: coverName ?? this.coverName, coverLocation: coverLocation ?? this.coverLocation, coverStorageId: coverStorageId ?? this.coverStorageId, coverSize: coverSize ?? this.coverSize,
    projectName: projectName ?? this.projectName, projectLocation: projectLocation ?? this.projectLocation, projectStorageId: projectStorageId ?? this.projectStorageId, projectSize: projectSize ?? this.projectSize,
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
    'coverName': coverName, 'coverLocation': coverLocation, 'coverStorageId': coverStorageId, 'coverSize': coverSize,
    'projectName': projectName, 'projectLocation': projectLocation, 'projectStorageId': projectStorageId, 'projectSize': projectSize,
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
      coverName: json['coverName'] as String? ?? '', coverLocation: json['coverLocation'] as String? ?? '', coverStorageId: json['coverStorageId'] as String? ?? '', coverSize: (json['coverSize'] as num?)?.toInt() ?? 0,
      projectName: json['projectName'] as String? ?? '', projectLocation: json['projectLocation'] as String? ?? '', projectStorageId: json['projectStorageId'] as String? ?? '', projectSize: (json['projectSize'] as num?)?.toInt() ?? 0,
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
  const MusicSubmissionPage({
    super.key,
    this.initialProjectData,
    this.initialAudioBytes,
    this.initialAudioName,
  });

  final Map<String, dynamic>? initialProjectData;
  final Uint8List? initialAudioBytes;
  final String? initialAudioName;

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
  final AudioPlayer _previewPlayer = AudioPlayer();
  String? _previewingId;
  bool _saving = false;
  final Map<String, String> _editorOwnedAttachments = {};
  String _rights = '原创';
  String? _editingId;
  String? _audioName;
  String? _audioLocation;
  String? _audioStorageId;
  int _audioSize = 0;
  String? _coverName, _coverLocation, _coverStorageId;
  int _coverSize = 0;
  String? _projectName, _projectLocation, _projectStorageId;
  int _projectSize = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
    if (widget.initialProjectData != null) _attachInitialProject(widget.initialProjectData!);
    if (widget.initialAudioBytes != null) {
      _attachInitialAudio(
        widget.initialAudioBytes!,
        widget.initialAudioName ?? 'rongyin-creator-preview.wav',
      );
    }
  }

  Future<void> _attachInitialAudio(Uint8List bytes, String name) async {
    try {
      if (bytes.isEmpty || bytes.length > 200 * 1024 * 1024) {
        throw const FormatException('生成的试听音频为空或超过 200 MB 限制。');
      }
      if (bytes.length < 44 ||
          utf8.decode(bytes.sublist(0, 4), allowMalformed: true) != 'RIFF' ||
          utf8.decode(bytes.sublist(8, 12), allowMalformed: true) != 'WAVE') {
        throw const FormatException('生成的试听音频不是有效 WAV 文件。');
      }
      final id = 'submission_' + DateTime.now().microsecondsSinceEpoch.toString();
      final location = await saveAudioFile(id: id, name: name, bytes: bytes);
      if (!mounted) {
        await removeAudioFile(id, location);
        return;
      }
      _editorOwnedAttachments[id] = location;
      setState(() {
        _audioName = name;
        _audioLocation = location;
        _audioStorageId = id;
        _audioSize = bytes.length;
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已自动生成并附加鼓机与旋律混合试听音频。')),
      );
    } catch (error) {
      if (mounted) setState(() => _error = '附加创作试听音频失败：$error');
    }
  }

  Future<void> _attachInitialProject(Map<String, dynamic> data) async {
    try {
      if (data['format'] != 'rongyin-creator-project') throw const FormatException('工程格式不受支持。');
      final bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(data)));
      if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) throw const FormatException('当前工程文件超过 5 MB 附件限制。');
      final id = 'submission_project_' + DateTime.now().microsecondsSinceEpoch.toString();
      final name = 'rongyin-creator-project.rongyin.json';
      final location = await saveAudioFile(id: id, name: name, bytes: bytes);
      if (!mounted) { await removeAudioFile(id, location); return; }
      _editorOwnedAttachments[id] = location;
      setState(() {
        _projectName = name;
        _projectLocation = location;
        _projectStorageId = id;
        _projectSize = bytes.length;
        if (_title.text.trim().isEmpty) _title.text = (data['name'] as String?)?.trim().isNotEmpty == true ? (data['name'] as String) : '绒音创作工程';
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('当前创作工程已直接附加到投稿草稿，请补充作品名称、创作者等信息。')));
    } catch (error) {
      if (mounted) setState(() => _error = '附加当前创作工程失败：$error');
    }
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
      if (!mounted) {
        await removeAudioFile(storageId, location);
        return;
      }
      _editorOwnedAttachments[storageId] = location;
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

  Future<void> _pickCover() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.image, allowMultiple: false, withData: kIsWeb);
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      if (file.size <= 0 || file.size > 10 * 1024 * 1024) throw StateError('封面图片需大于 0 且不超过 10 MB。');
      final storageId = 'submission_cover_' + DateTime.now().microsecondsSinceEpoch.toString();
      final location = await saveAudioFile(id: storageId, name: file.name, sourcePath: file.path, bytes: file.bytes);
      if (!mounted) { await removeAudioFile(storageId, location); return; }
      _editorOwnedAttachments[storageId] = location;
      setState(() { _coverName = file.name; _coverLocation = location; _coverStorageId = storageId; _coverSize = file.size; _error = null; });
    } catch (error) { if (mounted) setState(() => _error = '封面读取失败：$error'); }
  }

  Future<void> _pickProject() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json'], allowMultiple: false, withData: true);
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      if (file.size <= 0 || file.size > 5 * 1024 * 1024) throw StateError('创作工程文件需大于 0 且不超过 5 MB。');
      final bytes = file.bytes;
      if (bytes == null) throw StateError('无法读取工程文件内容，请重新选择。');
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map || decoded['format'] != 'rongyin-creator-project') throw StateError('这不是绒音创作工作台导出的工程文件。');
      final storageId = 'submission_project_' + DateTime.now().microsecondsSinceEpoch.toString();
      final location = await saveAudioFile(id: storageId, name: file.name, bytes: bytes);
      if (!mounted) { await removeAudioFile(storageId, location); return; }
      _editorOwnedAttachments[storageId] = location;
      setState(() { _projectName = file.name; _projectLocation = location; _projectStorageId = storageId; _projectSize = file.size; _error = null; });
    } catch (error) { if (mounted) setState(() => _error = '工程文件读取失败：$error'); }
  }

  Future<void> _save({required bool submit}) async {
    if (OfficialEasterEgg.tryConsumeAny(context, [_title, _artist, _description, _lyrics])) return;
    if (_saving) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = '请先填写歌曲名称。');
      return;
    }
    if (submit && (_audioName == null || _audioName!.isEmpty || _audioLocation == null || _audioLocation!.isEmpty)) {
      setState(() => _error = '正式提交前请先选择作品音频。');
      return;
    }
    if (!submit && _audioName == null && _projectName == null) {
      setState(() => _error = '草稿至少需要一份音频或创作工程。');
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
      audioName: _audioName ?? '',
      audioLocation: _audioLocation ?? '',
      audioStorageId: _audioStorageId ?? '',
      audioSize: _audioSize,
      coverName: _coverName ?? '', coverLocation: _coverLocation ?? '', coverStorageId: _coverStorageId ?? '', coverSize: _coverSize,
      projectName: _projectName ?? '', projectLocation: _projectLocation ?? '', projectStorageId: _projectStorageId ?? '', projectSize: _projectSize,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
      status: submit ? MusicSubmissionStatus.pendingNetwork : MusicSubmissionStatus.draft,
      reason: '',
    );
    _saving = true;
    var persisted = false;
    try {
      await MusicSubmissionStore.upsert(item);
      persisted = true;
      await _cleanupEditorAttachments(keep: {
        if (item.audioStorageId.isNotEmpty) item.audioStorageId,
        if (item.coverStorageId.isNotEmpty) item.coverStorageId,
        if (item.projectStorageId.isNotEmpty) item.projectStorageId,
      });
      if (old != null) {
        if (old.audioStorageId.isNotEmpty && old.audioStorageId != item.audioStorageId) await removeAudioFile(old.audioStorageId, old.audioLocation);
        if (old.coverStorageId.isNotEmpty && old.coverStorageId != item.coverStorageId) await removeAudioFile(old.coverStorageId, old.coverLocation);
        if (old.projectStorageId.isNotEmpty && old.projectStorageId != item.projectStorageId) await removeAudioFile(old.projectStorageId, old.projectLocation);
      }
      await _reload();
      if (!mounted) return;
      await _clearEditor(cleanupAttachments: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(submit
          ? '已加入待联网提交队列；音频尚未上传服务器，也未开始真实审核。'
          : '音乐作品及音频已保存到本机草稿箱。'),
      ));
    } catch (error) {
      try {
        await _cleanupEditorAttachments(keep: persisted
            ? {
                if (item.audioStorageId.isNotEmpty) item.audioStorageId,
                if (item.coverStorageId.isNotEmpty) item.coverStorageId,
                if (item.projectStorageId.isNotEmpty) item.projectStorageId,
              }
            : const <String>{});
      } catch (_) {
        // Keep the original save error; remaining tracked files can be retried on dispose.
      }
      if (mounted) setState(() => _error = '保存失败：$error');
    } finally {
      _saving = false;
    }
  }

  Future<void> _edit(LocalMusicSubmission item) async {
    await _cleanupEditorAttachments();
    if (!mounted) return;
    setState(() {
      _editingId = item.id;
      _title.text = item.title;
      _artist.text = item.artist;
      _description.text = item.description;
      _lyrics.text = item.lyrics;
      _rights = item.rights;
      _audioName = item.audioName.isEmpty ? null : item.audioName;
      _audioLocation = item.audioLocation.isEmpty ? null : item.audioLocation;
      _audioStorageId = item.audioStorageId.isEmpty ? null : item.audioStorageId;
      _audioSize = item.audioSize;
      _coverName = item.coverName.isEmpty ? null : item.coverName; _coverLocation = item.coverLocation.isEmpty ? null : item.coverLocation; _coverStorageId = item.coverStorageId.isEmpty ? null : item.coverStorageId; _coverSize = item.coverSize;
      _projectName = item.projectName.isEmpty ? null : item.projectName; _projectLocation = item.projectLocation.isEmpty ? null : item.projectLocation; _projectStorageId = item.projectStorageId.isEmpty ? null : item.projectStorageId; _projectSize = item.projectSize;
      _error = null;
    });
  }

  Future<void> _removeAttachment(String kind) async {
    LocalMusicSubmission? old;
    if (_editingId != null) {
      for (final item in _items) {
        if (item.id == _editingId) { old = item; break; }
      }
    }
    String? storageId;
    String? location;
    String? originalStorageId;
    if (kind == 'audio') {
      storageId = _audioStorageId;
      location = _audioLocation;
      originalStorageId = old?.audioStorageId;
    } else if (kind == 'cover') {
      storageId = _coverStorageId;
      location = _coverLocation;
      originalStorageId = old?.coverStorageId;
    } else {
      storageId = _projectStorageId;
      location = _projectLocation;
      originalStorageId = old?.projectStorageId;
    }
    if (storageId != null && storageId.isNotEmpty && storageId != originalStorageId) {
      await removeAudioFile(storageId, location ?? '');
      _editorOwnedAttachments.remove(storageId);
    }
    if (!mounted) return;
    setState(() {
      if (kind == 'audio') {
        _audioName = null; _audioLocation = null; _audioStorageId = null; _audioSize = 0;
      } else if (kind == 'cover') {
        _coverName = null; _coverLocation = null; _coverStorageId = null; _coverSize = 0;
      } else {
        _projectName = null; _projectLocation = null; _projectStorageId = null; _projectSize = 0;
      }
    });
  }

  Future<void> _cleanupEditorAttachments({Set<String> keep = const <String>{}}) async {
    final entries = _editorOwnedAttachments.entries.toList(growable: false);
    for (final entry in entries) {
      if (!keep.contains(entry.key)) {
        await removeAudioFile(entry.key, entry.value);
      }
      _editorOwnedAttachments.remove(entry.key);
    }
  }

  Future<void> _clearEditor({bool cleanupAttachments = true}) async {
    if (cleanupAttachments) await _cleanupEditorAttachments();
    if (!mounted) return;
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
      _coverName = null; _coverLocation = null; _coverStorageId = null; _coverSize = 0;
      _projectName = null; _projectLocation = null; _projectStorageId = null; _projectSize = 0;
      _error = null;
    });
  }

  Future<void> _delete(LocalMusicSubmission item) async {
    if (_saving) return;
    if (_previewingId == item.id) {
      await _previewPlayer.stop();
      if (mounted) setState(() => _previewingId = null);
    }
    if (_editingId == item.id) await _clearEditor();
    await MusicSubmissionStore.remove(item.id);
    if (item.audioStorageId.isNotEmpty) await removeAudioFile(item.audioStorageId, item.audioLocation);
    if (item.coverStorageId.isNotEmpty) await removeAudioFile(item.coverStorageId, item.coverLocation);
    if (item.projectStorageId.isNotEmpty) await removeAudioFile(item.projectStorageId, item.projectLocation);
    await _reload();
  }

  Future<void> _withdraw(LocalMusicSubmission item) async {
    await MusicSubmissionStore.upsert(item.copyWith(
      status: MusicSubmissionStatus.withdrawn,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
    await _reload();
  }

  AudioSource _buildSubmissionAudioSource({
    required String location,
    required String id,
    required String title,
  }) {
    final tag = MediaItem(id: id, album: '绒音音乐投稿', title: title);
    return kIsWeb
        ? AudioSource.uri(Uri.parse(location), tag: tag)
        : AudioSource.file(location, tag: tag);
  }

  Future<void> _setPreviewAudioSession(bool active) async {
    try {
      final session = await AudioSession.instance;
      if (active) {
        await session.configure(const AudioSessionConfiguration.music());
      }
      await session.setActive(active);
    } catch (_) {
      // Audio focus cleanup is best-effort; the player reports playback errors.
    }
  }

  Future<void> _previewEditorAudio() async {
    final location = _audioLocation;
    if (location == null || location.isEmpty) return;
    if (_previewingId == 'editor-audio') {
      await _previewPlayer.stop();
      await _setPreviewAudioSession(false);
      if (mounted) setState(() => _previewingId = null);
      return;
    }
    try {
      await _previewPlayer.stop();
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      final active = await session.setActive(true);
      if (!active) throw StateError('系统未授予音频播放焦点。');
      if (!mounted) return;
      setState(() => _previewingId = 'editor-audio');
      await _previewPlayer.setAudioSource(_buildSubmissionAudioSource(
        location: location,
        id: _audioStorageId ?? 'editor-audio',
        title: _audioName ?? '投稿音频试听',
      ));
      await _previewPlayer.setVolume(1);
      await _previewPlayer.seek(Duration.zero);
      await _previewPlayer.play();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('音频试听失败：$error')),
        );
      }
    } finally {
      await _setPreviewAudioSession(false);
      if (mounted && _previewingId == 'editor-audio') {
        setState(() => _previewingId = null);
      }
    }
  }

  Future<void> _previewAudio(LocalMusicSubmission item) async {
    if (item.audioLocation.isEmpty) return;
    if (_previewingId == item.id) {
      await _previewPlayer.stop();
      await _setPreviewAudioSession(false);
      if (mounted) setState(() => _previewingId = null);
      return;
    }
    try {
      await _previewPlayer.stop();
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      final active = await session.setActive(true);
      if (!active) throw StateError('系统未授予音频播放焦点。');
      if (!mounted) return;
      setState(() => _previewingId = item.id);
      await _previewPlayer.setAudioSource(_buildSubmissionAudioSource(
        location: item.audioLocation,
        id: item.id,
        title: item.title.isEmpty ? item.audioName : item.title,
      ));
      await _previewPlayer.setVolume(1);
      await _previewPlayer.seek(Duration.zero);
      await _previewPlayer.play();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('试听失败：$error')),
        );
      }
    } finally {
      await _setPreviewAudioSession(false);
      if (mounted && _previewingId == item.id) {
        setState(() => _previewingId = null);
      }
    }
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
    unawaited(_previewPlayer.dispose());
    if (!_saving) unawaited(_cleanupEditorAttachments());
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
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton.icon(onPressed: _pickCover, icon: const Icon(Icons.image_outlined), label: Text(_coverName == null ? '添加封面（10 MB内）' : '更换封面')),
                    OutlinedButton.icon(onPressed: _pickProject, icon: const Icon(Icons.folder_open_outlined), label: Text(_projectName == null ? '附加创作工程 JSON' : '更换创作工程')),
                  ]),
                  if (_audioName != null)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.audio_file_outlined),
                      title: Text(_audioName!, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('音频 · ${_sizeLabel(_audioSize)}'),
                      trailing: Wrap(
                        spacing: 0,
                        children: [
                          IconButton(
                            tooltip: _previewingId == 'editor-audio' ? '停止试听' : '试听已选音频',
                            onPressed: _previewEditorAudio,
                            icon: Icon(_previewingId == 'editor-audio'
                                ? Icons.stop_circle_outlined
                                : Icons.play_circle_outline),
                          ),
                          IconButton(
                            tooltip: '移除音频',
                            onPressed: () => _removeAttachment('audio'),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                  if (_coverName != null)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.image_outlined),
                      title: Text(_coverName!, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('封面 · ${_sizeLabel(_coverSize)}'),
                      trailing: IconButton(
                        tooltip: '移除封面',
                        onPressed: () => _removeAttachment('cover'),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  if (_projectName != null)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.folder_outlined),
                      title: Text(_projectName!, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('创作工程 · ${_sizeLabel(_projectSize)}'),
                      trailing: IconButton(
                        tooltip: '移除工程',
                        onPressed: () => _removeAttachment('project'),
                        icon: const Icon(Icons.close),
                      ),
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
                    if (_editingId != null) TextButton(onPressed: () { _clearEditor(); }, child: const Text('取消编辑')),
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
                onPreview: item.audioName.isEmpty ? null : () => _previewAudio(item),
                isPreviewing: _previewingId == item.id,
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
                onPreview: item.audioName.isEmpty ? null : () => _previewAudio(item),
                isPreviewing: _previewingId == item.id,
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
    this.onPreview,
    this.isPreviewing = false,
  });

  final LocalMusicSubmission item;
  final VoidCallback? onEdit;
  final VoidCallback? onWithdraw;
  final VoidCallback? onDelete;
  final VoidCallback? onPreview;
  final bool isPreviewing;

  @override
  Widget build(BuildContext context) {
    final date = DateTime.fromMillisecondsSinceEpoch(item.updatedAt);
    final status = musicSubmissionStatusLabel(item.status);
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.music_note)),
        title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${item.artist.isEmpty ? '未填写创作者' : item.artist} · ${item.audioName.isEmpty ? '工程草稿' : item.audioName}\n'
          '${item.coverName.isEmpty ? '无封面' : '封面：${item.coverName}'} · '
          '${item.projectName.isEmpty ? '无工程附件' : '工程：${item.projectName}'}\n'
          '$status · ${date.month}/${date.day}',
        ),
        isThreeLine: true,
        trailing: Wrap(
          spacing: 0,
          children: [
            if (onPreview != null)
              IconButton(
                tooltip: isPreviewing ? '停止试听' : '试听音频',
                onPressed: onPreview,
                icon: Icon(isPreviewing ? Icons.stop_circle_outlined : Icons.play_circle_outline),
              ),
            PopupMenuButton<String>(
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
          ],
        ),
      ),
    );
  }
}
