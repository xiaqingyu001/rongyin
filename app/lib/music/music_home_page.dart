import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'music_file_store.dart';
import 'music_submission_page.dart';
import '../visual/rongyin_modal.dart';
import '../visual/visual_settings_controller.dart';

class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.name,
    required this.location,
    required this.size,
    required this.importedAt,
  });

  final String id;
  final String name;
  final String location;
  final int size;
  final int importedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'location': location,
        'size': size,
        'importedAt': importedAt,
      };

  factory MusicTrack.fromJson(Map<String, dynamic> json) => MusicTrack(
        id: json['id'] as String,
        name: json['name'] as String? ?? '未命名音频',
        location: json['location'] as String,
        size: (json['size'] as num?)?.toInt() ?? 0,
        importedAt: (json['importedAt'] as num?)?.toInt() ?? 0,
      );
}

class MusicHomePage extends StatefulWidget {
  const MusicHomePage({this.settings, super.key});

  final VisualSettingsController? settings;

  @override
  State<MusicHomePage> createState() => _MusicHomePageState();
}

class _MusicHomePageState extends State<MusicHomePage> {
  Future<T?> _showMusicDialog<T>({
    required WidgetBuilder builder,
    bool barrierDismissible = true,
  }) {
    final settings = widget.settings;
    return showRongYinDialog<T>(
      context: context,
      builder: builder,
      barrierDismissible: barrierDismissible,
      maskEnabled: settings?.maskEnabled ?? true,
      maskOpacity: settings?.maskOpacity ?? 0.48,
    );
  }

  static const _tracksKey = 'rongyin.music.tracks.v1';
  static const _favoritesKey = 'rongyin.music.favorites.v1';
  static const _playlistsKey = 'rongyin.music.playlists.v1';
  static const _historyKey = 'rongyin.music.history.v1';

  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _playerStateSubscription;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  final List<MusicTrack> _tracks = [];
  final Set<String> _favorites = {};
  final List<Map<String, dynamic>> _playlists = [];
  final List<String> _history = [];

  bool _loaded = false;
  bool _importing = false;
  String _status = '';
  String _filter = '全部';
  String? _playingId;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    unawaited(_loadLibrary());
    _playerStateSubscription = _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed && _tracks.length > 1) {
        _playNext();
      }
      if (mounted) setState(() {});
    });
  }

  Future<void> _loadLibrary() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawTracks = prefs.getString(_tracksKey);
      if (rawTracks != null) {
        final decoded = jsonDecode(rawTracks) as List<dynamic>;
        _tracks
          ..clear()
          ..addAll(decoded.map((item) =>
              MusicTrack.fromJson(Map<String, dynamic>.from(item as Map))));
      }
      _favorites
        ..clear()
        ..addAll(prefs.getStringList(_favoritesKey) ?? const []);
      final rawPlaylists = prefs.getString(_playlistsKey);
      if (rawPlaylists != null) {
        try {
          final decodedPlaylists = jsonDecode(rawPlaylists);
          if (decodedPlaylists is List) {
            _playlists
              ..clear()
              ..addAll(decodedPlaylists
                  .map(_sanitizePlaylist)
                  .whereType<Map<String, dynamic>>());
          } else {
            _error = '歌单数据格式异常，已跳过无法读取的内容。';
          }
        } catch (error) {
          _playlists.clear();
          _error = '歌单数据损坏，已保留其他音乐库数据：$error';
        }
      }
      final rawHistory = prefs.getStringList(_historyKey) ?? const [];
      _history
        ..clear()
        ..addAll(rawHistory);
    } catch (error) {
      _error = '本地音乐库读取失败：$error';
    }
    if (mounted) setState(() => _loaded = true);
  }

  Map<String, dynamic>? _sanitizePlaylist(dynamic value) {
    if (value is! Map) return null;
    final rawId = value['id'];
    final rawName = value['name'];
    if (rawId is! String || rawId.trim().isEmpty ||
        rawName is! String || rawName.trim().isEmpty) {
      return null;
    }

    final rawTrackIds = value['trackIds'];
    final trackIds = <String>[];
    if (rawTrackIds is List) {
      for (final id in rawTrackIds) {
        if (id is String && id.trim().isNotEmpty && !trackIds.contains(id)) {
          trackIds.add(id);
        }
      }
    }

    return <String, dynamic>{
      'id': rawId.trim(),
      'name': rawName.trim(),
      'trackIds': trackIds,
    };
  }

  Future<void> _saveLibrary() async {
    final prefs = await SharedPreferences.getInstance();
    final results = await Future.wait([
      prefs.setString(
        _tracksKey,
        jsonEncode(_tracks.map((track) => track.toJson()).toList()),
      ),
      prefs.setStringList(_favoritesKey, _favorites.toList()),
      prefs.setString(_playlistsKey, jsonEncode(_playlists)),
      prefs.setStringList(_historyKey, _history.take(100).toList()),
    ]);
    if (results.any((saved) => !saved)) {
      throw StateError('SharedPreferences rejected music library persistence');
    }
  }

  Future<void> _savePlaylists(List<Map<String, dynamic>> playlists) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(_playlistsKey, jsonEncode(playlists));
    if (!saved) {
      throw StateError('SharedPreferences rejected playlist persistence');
    }
  }

  Future<void> _importMusic() async {
    if (_importing) return;
    setState(() {
      _importing = true;
      _status = '正在读取所选音频……';
      _error = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: true,
        withData: kIsWeb,
      );
      if (result == null || result.files.isEmpty) {
        if (mounted) setState(() => _status = '已取消导入。');
        return;
      }

      var imported = 0;
      var failed = 0;
      final importedTracks = <MusicTrack>[];
      for (var index = 0; index < result.files.length; index++) {
        final file = result.files[index];
        final id = '${DateTime.now().microsecondsSinceEpoch}_$index';
        try {
          final location = await saveAudioFile(
            id: id,
            name: file.name,
            sourcePath: file.path,
            bytes: file.bytes,
          );
          final track = MusicTrack(
            id: id,
            name: file.name,
            location: location,
            size: file.size,
            importedAt: DateTime.now().millisecondsSinceEpoch,
          );
          _tracks.add(track);
          importedTracks.add(track);
          imported++;
        } catch (_) {
          failed++;
        }
      }
      try {
        await _saveLibrary();
      } catch (_) {
        _tracks.removeWhere(
          (track) => importedTracks.any((added) => added.id == track.id),
        );
        for (final track in importedTracks) {
          try {
            await removeAudioFile(track.id, track.location);
          } catch (cleanupError) {
            debugPrint('Failed to roll back imported audio file: $cleanupError');
          }
        }
        try {
          await _saveLibrary();
        } catch (rollbackError) {
          debugPrint('Failed to roll back music library metadata: $rollbackError');
        }
        rethrow;
      }
      if (mounted) {
        setState(() => _status = '导入完成：成功 $imported 首，失败 $failed 首。');
      }
    } catch (error) {
      if (mounted) setState(() => _error = '导入失败：$error');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _play(MusicTrack track) async {
    if (mounted) {
      setState(() {
        _error = null;
        _playingId = track.id;
      });
    }
    try {
      if (kIsWeb) {
        await _player.setAudioSource(AudioSource.uri(
          Uri.parse(track.location),
          tag: MediaItem(id: track.id, title: track.name, album: '绒音本地音乐'),
        ));
      } else {
        await _player.setAudioSource(AudioSource.file(
          track.location,
          tag: MediaItem(id: track.id, title: track.name, album: '绒音本地音乐'),
        ));
      }
      await _player.play();
    } catch (error) {
      try {
        await _player.stop();
      } catch (_) {
        // Keep the original playback error as the user-facing failure.
      }
      if (mounted) {
        setState(() {
          _playingId = null;
          _error = '播放失败：$error';
        });
      }
      return;
    }

    _history.remove(track.id);
    _history.insert(0, track.id);
    try {
      await _saveLibrary();
    } catch (error) {
      if (mounted) {
        setState(() => _error = '歌曲已开始播放，但播放记录保存失败：$error');
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _togglePlayback() async {
    if (_playingId == null) {
      if (_visibleTracks.isNotEmpty) await _play(_visibleTracks.first);
      return;
    }
    try {
      if (_player.playing) {
        await _player.pause();
      } else {
        await _player.play();
      }
      if (mounted) setState(() => _error = null);
    } catch (error) {
      if (mounted) {
        setState(() => _error = '播放控制失败：$error');
      }
    }
  }

  Future<void> _playNext() async {
    if (_tracks.isEmpty) return;
    final index = _tracks.indexWhere((track) => track.id == _playingId);
    await _play(_tracks[(index + 1) % _tracks.length]);
  }

  Future<void> _playPrevious() async {
    if (_tracks.isEmpty) return;
    final index = _tracks.indexWhere((track) => track.id == _playingId);
    await _play(_tracks[(index <= 0 ? _tracks.length : index) - 1]);
  }

  Future<void> _toggleFavorite(MusicTrack track) async {
    final wasFavorite = _favorites.contains(track.id);
    setState(() {
      if (wasFavorite) {
        _favorites.remove(track.id);
      } else {
        _favorites.add(track.id);
      }
    });
    try {
      await _saveLibrary();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (wasFavorite) {
          _favorites.add(track.id);
        } else {
          _favorites.remove(track.id);
        }
        _error = '收藏状态保存失败：$error';
      });
    }
  }

  Future<void> _deleteTrack(MusicTrack track) async {
    final confirmed = await _showMusicDialog<bool>(
      builder: (context) => AlertDialog(
        title: const Text('删除本地歌曲？'),
        content: const Text('只会删除绒音复制到应用目录中的文件，不会删除手机原始文件。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('删除')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    if (_playingId == track.id) {
      try {
        await _player.stop();
      } catch (error) {
        if (mounted) setState(() => _error = '停止播放失败，歌曲未删除：$error');
        return;
      }
      _playingId = null;
    }

    final previousTracks = List<MusicTrack>.from(_tracks);
    final previousFavorites = Set<String>.from(_favorites);
    final previousHistory = List<String>.from(_history);
    final previousPlaylists = _playlists.map((playlist) {
      final copy = Map<String, dynamic>.from(playlist);
      copy['trackIds'] = List<String>.from(
        playlist['trackIds'] as List? ?? const [],
      );
      return copy;
    }).toList();

    _tracks.removeWhere((item) => item.id == track.id);
    _favorites.remove(track.id);
    _history.removeWhere((id) => id == track.id);
    for (final playlist in _playlists) {
      final ids = List<String>.from(playlist['trackIds'] as List? ?? const []);
      ids.remove(track.id);
      playlist['trackIds'] = ids;
    }

    try {
      await _saveLibrary();
    } catch (error) {
      _tracks
        ..clear()
        ..addAll(previousTracks);
      _favorites
        ..clear()
        ..addAll(previousFavorites);
      _history
        ..clear()
        ..addAll(previousHistory);
      _playlists
        ..clear()
        ..addAll(previousPlaylists);
      try {
        await _saveLibrary();
      } catch (rollbackError) {
        debugPrint('Failed to restore music metadata after deletion: $rollbackError');
      }
      if (mounted) {
        setState(() => _error = '音乐库保存失败，歌曲文件已保留：$error');
      }
      return;
    }

    try {
      await removeAudioFile(track.id, track.location);
    } catch (error) {
      if (mounted) {
        setState(() => _error = '歌曲已从音乐库移除，但本地文件清理失败：$error');
      }
      return;
    }
    if (mounted) setState(() {});
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _query = value);
    });
  }

  void _showPlaylistMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openPlaylist(String playlistId) async {
    final matches = _playlists.where((item) => item['id'] == playlistId);
    if (matches.isEmpty) return;
    final playlist = matches.first;
    final trackIds = List<String>.from(
      playlist['trackIds'] as List? ?? const [],
    );
    final playlistTracks = trackIds
        .map((id) {
          for (final track in _tracks) {
            if (track.id == id) return track;
          }
          return null;
        })
        .whereType<MusicTrack>()
        .toList();

    await _showMusicDialog<void>(
      builder: (dialogContext) => AlertDialog(
        title: Text(playlist['name'] as String? ?? '未命名歌单'),
        content: SizedBox(
          width: double.maxFinite,
          child: playlistTracks.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Text('这个歌单还没有歌曲。'),
                )
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: playlistTracks.length,
                    itemBuilder: (context, index) {
                      final track = playlistTracks[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.music_note),
                        title: Text(
                          track.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(_formatSize(track.size)),
                        onTap: () {
                          Navigator.pop(dialogContext);
                          _play(track);
                        },
                      );
                    },
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Future<void> _createPlaylist() async {
    final name = await _showMusicDialog<String>(
      builder: (_) => const _CreatePlaylistDialog(),
    );
    if (!mounted || name == null) return;

    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      _showPlaylistMessage('歌单名称不能为空。');
      return;
    }
    final normalizedKey = normalizedName.toLowerCase();
    if (_playlists.any((playlist) =>
        (playlist['name'] as String? ?? '').trim().toLowerCase() ==
        normalizedKey)) {
      _showPlaylistMessage('已经存在同名歌单，请换一个名称。');
      return;
    }

    final playlist = <String, dynamic>{
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'name': normalizedName,
      'trackIds': <String>[],
    };
    final updatedPlaylists = [..._playlists, playlist];
    try {
      await _savePlaylists(updatedPlaylists);
    } catch (error, stackTrace) {
      debugPrint('Playlist creation persistence failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showPlaylistMessage('歌单保存失败，请稍后重试。');
      return;
    }

    if (!mounted) return;
    setState(() {
      _playlists
        ..clear()
        ..addAll(updatedPlaylists);
    });
    _showPlaylistMessage('歌单已创建。');
  }

  Future<void> _addToPlaylist(MusicTrack track) async {
    if (_playlists.isEmpty) {
      await _createPlaylist();
      if (!mounted || _playlists.isEmpty) return;
    }

    final selectedPlaylistId = await _showMusicDialog<String>(
      builder: (dialogContext) => SimpleDialog(
        title: const Text('添加到歌单'),
        children: [
          for (final playlist in _playlists)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(
                dialogContext,
                playlist['id'] as String?,
              ),
              child: Text(playlist['name'] as String? ?? '未命名歌单'),
            ),
        ],
      ),
    );
    if (selectedPlaylistId == null || !mounted) return;

    final selectedExists = _playlists.any(
      (playlist) => playlist['id'] == selectedPlaylistId,
    );
    if (!selectedExists) {
      _showPlaylistMessage('该歌单已不存在，请重新选择。');
      return;
    }

    final updatedPlaylists = _playlists.map((playlist) {
      final updated = Map<String, dynamic>.from(playlist);
      final ids = List<String>.from(
        playlist['trackIds'] as List? ?? const [],
      );
      if (playlist['id'] == selectedPlaylistId && !ids.contains(track.id)) {
        ids.add(track.id);
      }
      updated['trackIds'] = ids;
      return updated;
    }).toList();

    try {
      await _savePlaylists(updatedPlaylists);
    } catch (error, stackTrace) {
      debugPrint('Adding track to playlist failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showPlaylistMessage('添加失败，歌单内容未更改。');
      return;
    }

    if (!mounted) return;
    setState(() {
      _playlists
        ..clear()
        ..addAll(updatedPlaylists);
    });
    _showPlaylistMessage('已添加到歌单。');
  }

  Future<void> _deletePlaylist(String playlistId) async {
    final playlistIndex = _playlists.indexWhere(
      (item) => item['id'] == playlistId,
    );
    if (playlistIndex < 0) return;
    final playlist = Map<String, dynamic>.from(_playlists[playlistIndex]);
    final confirmed = await _showMusicDialog<bool>(
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除歌单？'),
        content: Text('确定删除“${playlist['name']}”吗？歌曲文件不会被删除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final updatedPlaylists = [..._playlists]..removeWhere(
        (item) => item['id'] == playlistId);
    try {
      await _savePlaylists(updatedPlaylists);
    } catch (error, stackTrace) {
      debugPrint('Playlist deletion persistence failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showPlaylistMessage('删除失败，原歌单已保留。');
      return;
    }
    if (!mounted) return;
    setState(() {
      _playlists
        ..clear()
        ..addAll(updatedPlaylists);
    });
  }

  List<MusicTrack> get _visibleTracks {
    Iterable<MusicTrack> list = _tracks;
    if (_filter == '收藏') {
      list = list.where((track) => _favorites.contains(track.id));
    } else if (_filter == '最近') {
      final order = {for (var i = 0; i < _history.length; i++) _history[i]: i};
      list = list.where((track) => order.containsKey(track.id)).toList()
        ..sort((a, b) =>
            (order[a.id] ?? 9999).compareTo(order[b.id] ?? 9999));
    }
    if (_query.isNotEmpty) {
      list = list.where((track) =>
          track.name.toLowerCase().contains(_query.toLowerCase()));
    }
    return list.toList();
  }

  String _formatTime(Duration? duration) {
    if (duration == null) return '0:00';
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatSize(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    unawaited(_playerStateSubscription?.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tracks = _visibleTracks;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        const Text('让音乐，自由生长。',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        const Text('在星空下，收藏每一段旋律。'),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.queue_music_rounded)),
            title: const Text('音乐创作与投稿', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('管理音乐草稿、音频文件与投稿审核状态'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
              builder: (_) => const MusicSubmissionPage(),
            )),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.library_music_outlined),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('本地音乐库',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    Text('${_tracks.length} 首'),
                  ],
                ),
                const SizedBox(height: 8),
                Text('导入的音频会复制到绒音自己的应用目录，删除绒音副本不会影响手机原文件。',
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _importing ? null : _importMusic,
                    icon: _importing
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.add),
                    label: Text(_importing ? '正在导入……' : '导入手机音乐'),
                  ),
                ),
                if (_status.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(_status, style: const TextStyle(fontSize: 12)),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: TextStyle(
                      color: Theme.of(context).colorScheme.error, fontSize: 12)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _searchController,
          onChanged: _onSearchChanged,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: '搜索歌曲名称',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: '全部', label: Text('全部')),
            ButtonSegment(value: '收藏', label: Text('收藏')),
            ButtonSegment(value: '最近', label: Text('最近播放')),
          ],
          selected: {_filter},
          onSelectionChanged: (value) => setState(() => _filter = value.first),
        ),
        const SizedBox(height: 8),
        if (!_loaded)
          const Center(child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ))
        else if (tracks.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('还没有歌曲，导入几首开始吧。')),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (final track in tracks)
                  ListTile(
                    leading: CircleAvatar(
                      child: Icon(_playingId == track.id
                          ? Icons.equalizer
                          : Icons.music_note),
                    ),
                    title: Text(track.name, maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    subtitle: Text(_formatSize(track.size)),
                    onTap: () => _play(track),
                    trailing: PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'play') _play(track);
                        if (value == 'favorite') _toggleFavorite(track);
                        if (value == 'playlist') _addToPlaylist(track);
                        if (value == 'delete') _deleteTrack(track);
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(value: 'play', child: Text('播放')),
                        PopupMenuItem(
                          value: 'favorite',
                          child: Text(_favorites.contains(track.id) ? '取消收藏' : '收藏'),
                        ),
                        const PopupMenuItem(
                            value: 'playlist', child: Text('添加到歌单')),
                        const PopupMenuItem(value: 'delete', child: Text('删除本地副本')),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(
                child: Text('我的歌单',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            TextButton.icon(
              onPressed: _createPlaylist,
              icon: const Icon(Icons.add),
              label: const Text('新建'),
            ),
          ],
        ),
        if (_playlists.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('创建歌单，整理喜欢的音乐。'),
            ),
          )
        else
          for (var i = 0; i < _playlists.length; i++)
            Card(
              child: ListTile(
                leading: const Icon(Icons.queue_music),
                title: Text(_playlists[i]['name'] as String),
                subtitle: Text('${(_playlists[i]['trackIds'] as List? ?? const []).length} 首歌曲'),
                onTap: () => _openPlaylist(_playlists[i]['id'] as String),
                trailing: IconButton(
                  tooltip: '删除歌单',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _deletePlaylist(_playlists[i]['id'] as String),
                ),
              ),
            ),
        const SizedBox(height: 16),
        _buildPlayerCard(context),
      ],
    );
  }

  Widget _buildPlayerCard(BuildContext context) {
    MusicTrack? current;
    for (final track in _tracks) {
      if (track.id == _playingId) { current = track; break; }
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('正在播放',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(current?.name ?? '尚未播放',
                maxLines: 1, overflow: TextOverflow.ellipsis),
            StreamBuilder<Duration>(
              stream: _player.positionStream,
              builder: (context, snapshot) {
                final position = snapshot.data ?? Duration.zero;
                final duration = _player.duration ?? Duration.zero;
                final max = duration.inMilliseconds.toDouble().clamp(1.0, double.infinity).toDouble();
                final value = position.inMilliseconds.toDouble().clamp(0.0, max).toDouble();
                return Column(
                  children: [
                    Slider(
                      min: 0,
                      max: max,
                      value: value,
                      onChanged: duration == Duration.zero
                          ? null
                          : (v) => _player.seek(Duration(milliseconds: v.round())),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_formatTime(position),
                            style: const TextStyle(fontSize: 11)),
                        Text(_formatTime(duration),
                            style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                  ],
                );
              },
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                    onPressed: _playPrevious,
                    icon: const Icon(Icons.skip_previous)),
                StreamBuilder<PlayerState>(
                  stream: _player.playerStateStream,
                  builder: (context, snapshot) {
                    final playing = snapshot.data?.playing ?? false;
                    return IconButton.filled(
                      onPressed: _togglePlayback,
                      icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                    );
                  },
                ),
                IconButton(
                    onPressed: _playNext,
                    icon: const Icon(Icons.skip_next)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


class _CreatePlaylistDialog extends StatefulWidget {
  const _CreatePlaylistDialog();

  @override
  State<_CreatePlaylistDialog> createState() => _CreatePlaylistDialogState();
}

class _CreatePlaylistDialogState extends State<_CreatePlaylistDialog> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _submit() {
    Navigator.of(context, rootNavigator: true)
        .pop<String>(_controller.text.trim());
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('新建歌单'),
      content: TextField(
        controller: _controller,
        focusNode: _focusNode,
        textInputAction: TextInputAction.done,
        maxLength: 30,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: '输入歌单名称'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context, rootNavigator: true)
              .pop<String?>(null),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('创建'),
        ),
      ],
    );
  }
}
