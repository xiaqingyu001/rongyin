import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'music_file_store.dart';
import 'music_playlist_events.dart';
import 'music_submission_page.dart';
import '../creator/creator_workbench_page.dart';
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
  const MusicHomePage({this.settings, this.onRequestCommunity, super.key});

  final VisualSettingsController? settings;
  final VoidCallback? onRequestCommunity;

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
  final String _filter = '全部';
  String? _playingId;
  String? _error;
  String _query = '';
  String _homeSection = '推荐';
  int _sectionIndex = 1;
  bool _handoffPending = false;
  late final PageController _sectionController = PageController(initialPage: 1);

  @override
  void initState() {
    super.initState();
    MusicPlaylistEvents.revision.addListener(_refreshPlaylistsFromStorage);
    unawaited(_loadLibrary());
    _playerStateSubscription = _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed &&
          _requestedTrackId == null) {
        // A manual selection/skip already queued by the user takes priority
        // over the automatic next-track transition from the completed event.
        if (_tracks.length > 1) {
          unawaited(_playNext());
        } else if (mounted) {
          setState(() => _playingId = null);
        }
      }
      if (mounted) setState(() {});
    });
  }

  Future<void> _refreshPlaylistsFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_playlistsKey);
      final decoded = raw == null ? <dynamic>[] : jsonDecode(raw);
      if (decoded is! List) return;
      final playlists = decoded
          .map(_sanitizePlaylist)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _playlists
          ..clear()
          ..addAll(playlists);
      });
    } catch (error) {
      debugPrint('Refreshing playlists failed: $error');
    }
  }

  Future<void> _loadLibrary() async {
    final warnings = <String>[];
    try {
      final prefs = await SharedPreferences.getInstance();

      final rawTracks = prefs.getString(_tracksKey);
      if (rawTracks != null) {
        try {
          final decoded = jsonDecode(rawTracks);
          if (decoded is List) {
            final validTracks = <MusicTrack>[];
            for (final item in decoded) {
              if (item is! Map) continue;
              try {
                final track =
                    MusicTrack.fromJson(Map<String, dynamic>.from(item));
                if (track.id.trim().isNotEmpty &&
                    track.location.trim().isNotEmpty) {
                  validTracks.add(track);
                }
              } catch (_) {
                // Skip one malformed entry without losing the rest of the library.
              }
            }
            _tracks
              ..clear()
              ..addAll(validTracks);
            if (validTracks.length != decoded.length) {
              warnings.add('部分异常歌曲记录已跳过');
            }
          } else {
            warnings.add('音乐数据格式异常');
          }
        } catch (_) {
          warnings.add('音乐数据损坏');
        }
      }

      try {
        _favorites
          ..clear()
          ..addAll(prefs.getStringList(_favoritesKey) ?? const []);
      } catch (_) {
        warnings.add('收藏数据无法读取');
      }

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
            warnings.add('歌单数据格式异常');
          }
        } catch (_) {
          warnings.add('歌单数据损坏');
        }
      }

      try {
        _history
          ..clear()
          ..addAll(prefs.getStringList(_historyKey) ?? const []);
      } catch (_) {
        warnings.add('播放记录无法读取');
      }
    } catch (error) {
      warnings.add('本地音乐库读取失败：$error');
    }

    if (warnings.isNotEmpty) {
      _error = '${warnings.join('；')}。其他可读取的数据已正常保留。';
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

  Future<void> _persistenceQueue = Future<void>.value();

  Future<void> _enqueuePersistence(Future<void> Function() operation) async {
    final previous = _persistenceQueue;
    final turn = Completer<void>();
    _persistenceQueue = turn.future;
    try {
      await previous;
      await operation();
    } finally {
      // Complete successfully even when this write fails, so later writes
      // are not permanently blocked by an earlier persistence error.
      turn.complete();
    }
  }

  Future<void> _saveLibrary() async {
    // Capture one consistent in-memory snapshot before waiting in the queue.
    final tracksJson =
        jsonEncode(_tracks.map((track) => track.toJson()).toList());
    final favorites = _favorites.toList();
    final playlistsJson = jsonEncode(_playlists);
    final history = _history.take(100).toList();

    await _enqueuePersistence(() async {
      final prefs = await SharedPreferences.getInstance();
      final results = await Future.wait([
        prefs.setString(_tracksKey, tracksJson),
        prefs.setStringList(_favoritesKey, favorites),
        prefs.setString(_playlistsKey, playlistsJson),
        prefs.setStringList(_historyKey, history),
      ]);
      if (results.any((saved) => !saved)) {
        throw StateError('SharedPreferences rejected music library persistence');
      }
    });
  }

  Future<void> _savePlaylists(List<Map<String, dynamic>> playlists) async {
    final playlistsJson = jsonEncode(playlists);
    await _enqueuePersistence(() async {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString(_playlistsKey, playlistsJson);
      if (!saved) {
        throw StateError('SharedPreferences rejected playlist persistence');
      }
    });
    MusicPlaylistEvents.notifyChanged();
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

  int _playRequestId = 0;
  String? _requestedTrackId;
  Future<void> _playQueue = Future<void>.value();

  Future<void> _play(MusicTrack track) {
    final requestId = ++_playRequestId;
    _requestedTrackId = track.id;
    final operation = _playQueue.then((_) async {
      try {
        await _performPlay(track, requestId);
      } finally {
        // An older queued request must never clear a newer request's target.
        if (requestId == _playRequestId) _requestedTrackId = null;
      }
    });
    // Keep the queue usable after a failed request while returning the
    // original operation to its caller for normal error handling.
    _playQueue = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Queued playback request failed: $error');
      },
    );
    return operation;
  }

  Future<void> _performPlay(MusicTrack track, int requestId) async {
    if (requestId != _playRequestId) return;
    if (mounted) {
      setState(() {
        _error = null;
        _playingId = track.id;
      });
    }
    try {
      final source = kIsWeb
          ? AudioSource.uri(
              Uri.parse(track.location),
              tag: MediaItem(
                id: track.id,
                title: track.name,
                album: '绒音本地音乐',
              ),
            )
          : AudioSource.file(
              track.location,
              tag: MediaItem(
                id: track.id,
                title: track.name,
                album: '绒音本地音乐',
              ),
            );
      await _player.setAudioSource(source);

      // A newer tap may have arrived while the source was loading.
      // Do not start the now-obsolete track.
      if (requestId != _playRequestId) return;
      await _player.play();
      if (requestId != _playRequestId) {
        await _player.stop();
        return;
      }
      // Playback is now active; completion events must be allowed to trigger
      // auto-advance even while the history write below is still finishing.
      if (_requestedTrackId == track.id) _requestedTrackId = null;
    } catch (error) {
      if (requestId == _playRequestId) {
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
      }
      return;
    }

    if (requestId != _playRequestId) return;
    _history.remove(track.id);
    _history.insert(0, track.id);
    try {
      await _saveLibrary();
    } catch (error) {
      if (mounted && requestId == _playRequestId) {
        setState(() => _error = '歌曲已开始播放，但播放记录保存失败：$error');
      }
    }
    if (mounted && requestId == _playRequestId) setState(() {});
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
    if (_playingId == null || _tracks.isEmpty) return;
    final index = _tracks.indexWhere((track) => track.id == _playingId);
    if (index < 0) return;
    await _play(_tracks[(index + 1) % _tracks.length]);
  }

  Future<void> _playPrevious() async {
    if (_playingId == null || _tracks.isEmpty) return;
    final index = _tracks.indexWhere((track) => track.id == _playingId);
    if (index < 0) return;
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

    final isPlayingTrack = _playingId == track.id;
    final isRequestedTrack = _requestedTrackId == track.id;
    if (isPlayingTrack || isRequestedTrack) {
      // Invalidate only a request targeting the deleted track. A newer request
      // for another song must remain valid while the current track is removed.
      if (isRequestedTrack) {
        ++_playRequestId;
        _requestedTrackId = null;
      }
      try {
        await _playQueue;
        // The queue may have advanced to another song while we were waiting.
        // Stop only if the deleted track is still the active one.
        if (_playingId == track.id) {
          await _player.stop();
          _playingId = null;
        }
      } catch (error) {
        if (mounted) setState(() => _error = '停止播放失败，歌曲未删除：$error');
        return;
      }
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
      if (mounted) setState(() => _query = value.trim());
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() => _query = '');
  }

  void _showPlaylistMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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

  String _formatSize(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  void dispose() {
    // Invalidate any queued/in-flight playback before disposing the player.
    // A late source-load completion must not attempt to start playback after
    // this page has been removed from the widget tree.
    ++_playRequestId;
    _requestedTrackId = null;
    MusicPlaylistEvents.revision.removeListener(_refreshPlaylistsFromStorage);
    _searchDebounce?.cancel();
    _searchController.dispose();
    _sectionController.dispose();
    unawaited(_playerStateSubscription?.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  static const _homeSections = ['雷达', '推荐', '发现', '排行榜', '创作'];

  void _selectHomeSection(String section) {
    final index = _homeSections.indexOf(section);
    if (index < 0) return;
    _handoffPending = false;
    setState(() {
      _sectionIndex = index;
      _homeSection = section;
    });
    if (_sectionController.hasClients) {
      _sectionController.animateToPage(
        index,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _onHomeSectionChanged(int index) {
    if (index < 0 || index >= _homeSections.length) return;
    _handoffPending = false;
    if (!mounted) return;
    setState(() {
      _sectionIndex = index;
      _homeSection = _homeSections[index];
    });
  }

  bool _handleSectionOverscroll(OverscrollNotification notification) {
    if (_sectionIndex == _homeSections.length - 1 &&
        notification.metrics.axis == Axis.horizontal &&
        notification.overscroll > 0 &&
        !_handoffPending) {
      _handoffPending = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onRequestCommunity?.call();
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tracks = _visibleTracks;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: _buildMusicSearch(),
        ),
        const SizedBox(height: 8),
        _buildHomeTabs(),
        Expanded(
          child: NotificationListener<OverscrollNotification>(
            onNotification: _handleSectionOverscroll,
            child: PageView(
              controller: _sectionController,
              onPageChanged: _onHomeSectionChanged,
              children: [
                _buildRadarSection(),
                _buildRecommendationSection(tracks),
                _buildDiscoverySection(tracks),
                _buildLeaderboardSection(),
                _buildCreationSection(),
              ],
            ),
          ),
        ),
        if (_status.isNotEmpty || _error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_status.isNotEmpty)
                  Text(_status, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                if (_error != null)
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
              ],
            ),
          ),
        if (_playingId != null || _tracks.isNotEmpty) _buildMiniPlayer(),
      ],
    );
  }

  Widget _sectionList(String key, List<Widget> children) => ListView(
    key: PageStorageKey<String>('music-section-$key'),
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
    children: children,
  );

  Widget _buildRadarSection() => _sectionList('radar', [
    _buildSectionHeader('音乐雷达', '探索附近'),
    Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.radar_rounded, size: 36),
            const SizedBox(height: 12),
            const Text('发现此刻值得听见的声音', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('音乐雷达将逐步整合你的音乐兴趣、创作者动态与新作品。', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    ),
    const SizedBox(height: 16),
    _buildEmptyHint('个性化雷达服务尚未接入，当前不会展示虚构的实时数据。', Icons.radar_outlined),
  ]);

  Widget _buildRecommendationSection(List<MusicTrack> tracks) => _sectionList('recommend', [
    _buildHeroCard(),
    const SizedBox(height: 20),
    _buildQuickEntries(),
    const SizedBox(height: 22),
    _buildSectionHeader('为你发现', '更多'),
    _buildDiscoveryCards(),
    const SizedBox(height: 22),
    _buildSectionHeader('最近播放', '全部'),
    if (_history.isEmpty) _buildEmptyHint('播放过的音乐会出现在这里', Icons.history)
    else ..._history.take(4).map((id) {
      final matches = _tracks.where((track) => track.id == id);
      return matches.isEmpty ? const SizedBox.shrink() : _buildTrackTile(matches.first);
    }),
    const SizedBox(height: 22),
    _buildSectionHeader('我的音乐', '管理'),
    _buildLibrarySummary(tracks),
  ]);

  Widget _buildDiscoverySection(List<MusicTrack> tracks) => _sectionList('discover', [
    _buildSectionHeader('探索音乐', '按类型发现'),
    _buildDiscoveryCards(expanded: true),
    const SizedBox(height: 20),
    _buildSectionHeader('原创音乐', '创作者中心'),
    _buildCreatorEntry(),
    const SizedBox(height: 20),
    _buildSectionHeader('本地音乐', '我的音乐'),
    _buildLibrarySummary(tracks),
  ]);

  Widget _buildLeaderboardSection() => _sectionList('leaderboard', [
    _buildSectionHeader('音乐排行榜', '持续更新'),
    _buildEmptyHint('排行榜数据服务尚未接入，接入后将在这里展示真实榜单。', Icons.leaderboard_outlined),
  ]);

  Widget _buildCreationSection() => CreatorWorkbenchPage(
    settings: widget.settings,
    key: const PageStorageKey<String>('music-creator-workbench'),
  );

  Widget _buildMusicSearch() => TextField(
    controller: _searchController,
    onChanged: _onSearchChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: '搜索本地歌曲名称',
      prefixIcon: const Icon(Icons.search_rounded),
      suffixIcon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_query.isNotEmpty || _searchController.text.isNotEmpty)
            IconButton(
              tooltip: '清除搜索',
              onPressed: _clearSearch,
              icon: const Icon(Icons.close_rounded),
            ),
          IconButton(
            tooltip: '导入本地音乐',
            onPressed: _importing ? null : _importMusic,
            icon: _importing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
      filled: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
    ),
  );

  Widget _buildHomeTabs() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(children: [
      for (final label in _homeSections)
        Padding(
          padding: const EdgeInsets.only(right: 22),
          child: InkWell(
            onTap: () => _selectHomeSection(label),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(children: [
                Text(label, style: TextStyle(fontSize: 16, fontWeight: _homeSection == label ? FontWeight.w800 : FontWeight.w500, color: _homeSection == label ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 5),
                AnimatedContainer(duration: const Duration(milliseconds: 180), width: _homeSection == label ? 20 : 0, height: 3, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(3))),
              ]),
            ),
          ),
        ),
    ]),
  );

  Widget _buildHeroCard() => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF243D68), Color(0xFF51416F), Color(0xFF292B49)])),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [Icon(Icons.auto_awesome_rounded, color: Color(0xFFD9E5FF), size: 18), SizedBox(width: 7), Text('RONGYIN MUSIC', style: TextStyle(color: Color(0xFFD9E5FF), fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w700))]),
      const SizedBox(height: 17),
      const Text('让每一种声音\n都能被听见。', style: TextStyle(color: Colors.white, fontSize: 25, height: 1.28, fontWeight: FontWeight.w800)),
      const SizedBox(height: 9),
      Text('发现音乐，也发现创作它的人。', style: TextStyle(color: Colors.white.withValues(alpha: .78), fontSize: 13)),
      const SizedBox(height: 17),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _heroAction('探索音乐', Icons.explore_outlined, () => _selectHomeSection('发现')),
        _heroAction('开始创作', Icons.graphic_eq_rounded, () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const MusicSubmissionPage()))),
      ]),
    ]),
  );

  Widget _heroAction(String label, IconData icon, VoidCallback onTap) => OutlinedButton.icon(
    onPressed: onTap, icon: Icon(icon, size: 17), label: Text(label),
    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: Colors.white.withValues(alpha: .42)), backgroundColor: Colors.white.withValues(alpha: .10)),
  );

  Widget _buildQuickEntries() {
    final entries = <({String label, IconData icon, VoidCallback action})>[
      (label: '每日推荐', icon: Icons.today_outlined, action: () => _showPlaylistMessage('个性化推荐服务接入后开放。')),
      (label: '私人漫游', icon: Icons.headphones_rounded, action: () => _showPlaylistMessage('个性化漫游服务接入后开放。')),
      (label: '排行榜', icon: Icons.leaderboard_outlined, action: () => _selectHomeSection('排行榜')),
      (label: '新歌原创', icon: Icons.mic_none_rounded, action: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const MusicSubmissionPage()))),
    ];
    return Row(children: [
      for (final entry in entries)
        Expanded(child: InkWell(onTap: entry.action, borderRadius: BorderRadius.circular(14), child: Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Column(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: .65), borderRadius: BorderRadius.circular(16)), child: Icon(entry.icon, color: Theme.of(context).colorScheme.primary)),
          const SizedBox(height: 7),
          Text(entry.label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ])))),
    ]);
  }

  Widget _buildDiscoveryCards({bool expanded = false}) {
    final items = <({String title, String subtitle, IconData icon, List<Color> colors})>[
      (title: '流行现场', subtitle: '熟悉旋律与新鲜表达', icon: Icons.graphic_eq, colors: [Color(0xFF425E91), Color(0xFF7186B8)]),
      (title: '独立与原创', subtitle: '听见创作者自己的声音', icon: Icons.mic_external_on_outlined, colors: [Color(0xFF694F83), Color(0xFF9B78A9)]),
      (title: '电子与节奏', subtitle: '让律动带你进入状态', icon: Icons.equalizer_rounded, colors: [Color(0xFF315F68), Color(0xFF5A9A9A)]),
      (title: '轻音乐', subtitle: '给日常留一点空白', icon: Icons.nights_stay_outlined, colors: [Color(0xFF465477), Color(0xFF8B8BB8)]),
    ];
    return GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: items.length, gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: expanded ? 1.65 : 1.8), itemBuilder: (context, index) {
      final item = items[index];
      return Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(borderRadius: BorderRadius.circular(17), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: item.colors)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Icon(item.icon, color: Colors.white, size: 23),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(item.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: .78), fontSize: 10)),
        ]),
      ]));
    });
  }

  Widget _buildSectionHeader(String title, String action) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [
    Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
    TextButton(onPressed: action == '新建歌单' ? _createPlaylist : action == '创作者中心' ? () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const MusicSubmissionPage())) : action == '管理' ? () => _showPlaylistMessage('歌单已移至“我的”页面。') : null, child: Text(action)),
  ]));

  Widget _buildEmptyHint(String message, IconData icon) => Container(padding: const EdgeInsets.symmetric(vertical: 23, horizontal: 16), decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerLow, borderRadius: BorderRadius.circular(16)), child: Column(children: [
    Icon(icon, size: 27, color: Theme.of(context).colorScheme.onSurfaceVariant),
    const SizedBox(height: 8),
    Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
  ]));

  Widget _buildCreatorEntry() => Card(child: ListTile(leading: const CircleAvatar(child: Icon(Icons.auto_awesome)), title: const Text('让原创作品被更多人听见'), subtitle: const Text('管理作品、编辑信息并提交审核'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const MusicSubmissionPage()))));

  Widget _buildLibrarySummary(List<MusicTrack> tracks) => Card(child: Padding(padding: const EdgeInsets.all(13), child: Column(children: [
    Row(children: [
      const CircleAvatar(child: Icon(Icons.library_music_outlined)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('本地音乐库', style: TextStyle(fontWeight: FontWeight.w800)),
        Text('${_tracks.length} 首歌曲 · ${_favorites.length} 首收藏', style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ])),
      IconButton(onPressed: _importing ? null : _importMusic, icon: const Icon(Icons.add_circle_outline), tooltip: '导入音乐'),
    ]),
    if (!_loaded) const Padding(padding: EdgeInsets.all(18), child: CircularProgressIndicator())
    else if (tracks.isEmpty) _buildEmptyHint('导入手机中的音频，建立自己的音乐库。', Icons.library_music_outlined)
    else ...tracks.take(5).map(_buildTrackTile),
  ])));

  Widget _buildTrackTile(MusicTrack track) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Container(width: 43, height: 43, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(11)), child: Icon(_playingId == track.id ? Icons.equalizer_rounded : Icons.music_note_rounded, color: Theme.of(context).colorScheme.primary)),
    title: Text(track.name, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(_playingId == track.id ? '正在播放' : _formatSize(track.size), style: const TextStyle(fontSize: 11)),
    onTap: () => _play(track),
    trailing: PopupMenuButton<String>(onSelected: (value) {
      if (value == 'play') _play(track);
      if (value == 'favorite') _toggleFavorite(track);
      if (value == 'playlist') _addToPlaylist(track);
      if (value == 'delete') _deleteTrack(track);
    }, itemBuilder: (context) => [
      const PopupMenuItem(value: 'play', child: Text('播放')),
      PopupMenuItem(value: 'favorite', child: Text(_favorites.contains(track.id) ? '取消收藏' : '收藏')),
      const PopupMenuItem(value: 'playlist', child: Text('添加到歌单')),
      const PopupMenuItem(value: 'delete', child: Text('删除本地副本')),
    ]),
  );

  Widget _buildMiniPlayer() {
    MusicTrack? current;
    for (final track in _tracks) { if (track.id == _playingId) { current = track; break; } }
    return Material(elevation: 8, color: Theme.of(context).colorScheme.surface, child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(13, 8, 13, 7), child: Row(children: [
      Container(width: 42, height: 42, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(10)), child: Icon(Icons.music_note_rounded, color: Theme.of(context).colorScheme.primary)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(current?.name ?? '选择一首音乐开始播放', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        Text(current == null ? '绒音音乐播放器' : '本地音乐 · ${_formatSize(current.size)}', style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ])),
      IconButton(onPressed: _playingId == null ? null : _playPrevious, icon: const Icon(Icons.skip_previous_rounded)),
      StreamBuilder<PlayerState>(stream: _player.playerStateStream, builder: (context, snapshot) => IconButton.filledTonal(onPressed: _togglePlayback, icon: Icon((snapshot.data?.playing ?? false) ? Icons.pause_rounded : Icons.play_arrow_rounded))),
      IconButton(onPressed: _playingId == null ? null : _playNext, icon: const Icon(Icons.skip_next_rounded)),
    ]))));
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
