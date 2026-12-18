import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../easter_egg/official_easter_egg.dart';
import '../music/music_playlist_events.dart';

class MyPage extends StatefulWidget {
  const MyPage({this.onOpenAccount, super.key});

  final VoidCallback? onOpenAccount;

  @override
  State<MyPage> createState() => _MyPageState();
}

class _MyPageState extends State<MyPage> {
  static const _playlistsKey = 'rongyin.music.playlists.v1';
  static const _tracksKey = 'rongyin.music.tracks.v1';
  List<Map<String, dynamic>> _playlists = [];
  Map<String, Map<String, dynamic>> _tracks = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    MusicPlaylistEvents.revision.addListener(_loadPlaylists);
    _loadPlaylists();
  }

  @override
  void dispose() {
    MusicPlaylistEvents.revision.removeListener(_loadPlaylists);
    super.dispose();
  }

  Future<void> _loadPlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_playlistsKey);
      final decoded = raw == null ? <dynamic>[] : jsonDecode(raw);
      final rawTracks = prefs.getString(_tracksKey);
      final decodedTracks = rawTracks == null ? <dynamic>[] : jsonDecode(rawTracks);
      final tracks = <String, Map<String, dynamic>>{};
      if (decodedTracks is List) {
        for (final item in decodedTracks) {
          if (item is! Map) continue;
          final id = item['id'];
          final name = item['name'];
          if (id is String && name is String) {
            tracks[id] = Map<String, dynamic>.from(item);
          }
        }
      }
      final playlists = <Map<String, dynamic>>[];
      if (decoded is List) {
        for (final item in decoded) {
          if (item is! Map) continue;
          final id = item['id'];
          final name = item['name'];
          if (id is! String || id.trim().isEmpty ||
              name is! String || name.trim().isEmpty) {
            continue;
          }
          final ids = item['trackIds'];
          playlists.add({
            'id': id,
            'name': name,
            'trackIds': ids is List
                ? ids.whereType<String>().toList(growable: false)
                : <String>[],
          });
        }
      }
      if (!mounted) return;
      setState(() {
        _playlists = playlists;
        _tracks = tracks;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '读取歌单失败：$error';
      });
    }
  }

  Future<void> _createPlaylist() async {
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => const _CreatePlaylistDialog(),
    );
    if (!mounted || name == null) return;
    final normalized = name.trim();
    if (normalized.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('歌单名称不能为空。')),
      );
      return;
    }
    if (_playlists.any((item) =>
        (item['name'] as String).toLowerCase() == normalized.toLowerCase())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已经存在同名歌单，请换一个名称。')),
      );
      return;
    }
    final updated = [
      ..._playlists,
      {
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'name': normalized,
        'trackIds': <String>[],
      },
    ];
    await _save(updated);
  }

  Future<void> _openPlaylist(Map<String, dynamic> playlist) async {
    final ids = playlist['trackIds'] as List<String>? ?? const <String>[];
    final tracks = ids
        .map((id) => _tracks[id])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(playlist['name'] as String),
        content: tracks.isEmpty
            ? const Text('这个歌单还没有歌曲。')
            : SizedBox(
                width: 360,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final track in tracks)
                      ListTile(
                        leading: const Icon(Icons.music_note_outlined),
                        title: Text(track['name'] as String? ?? '未命名歌曲'),
                      ),
                  ],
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

  Future<void> _deletePlaylist(Map<String, dynamic> playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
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
    final updated = _playlists
        .where((item) => item['id'] != playlist['id'])
        .toList(growable: false);
    await _save(updated);
  }

  Future<void> _save(List<Map<String, dynamic>> updated) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString(_playlistsKey, jsonEncode(updated));
      if (!saved) throw StateError('本地存储未接受歌单数据');
      if (!mounted) return;
      setState(() {
        _playlists = updated;
        _error = null;
      });
      MusicPlaylistEvents.notifyChanged();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('保存歌单失败：$error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      key: const PageStorageKey<String>('my-page'),
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: colors.primaryContainer,
              child: Icon(Icons.person_outline, color: colors.primary),
            ),
            title: const Text('我的音乐空间'),
            subtitle: const Text('个人资料、收藏、作品与成就将逐步汇集于此。'),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: Text('我的歌单',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            ),
            IconButton(
              tooltip: '刷新歌单',
              onPressed: _loadPlaylists,
              icon: const Icon(Icons.refresh),
            ),
            FilledButton.tonalIcon(
              onPressed: _createPlaylist,
              icon: const Icon(Icons.add),
              label: const Text('新建'),
            ),
          ],
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_error!),
          ))
        else if (_playlists.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Icon(Icons.queue_music_outlined,
                      size: 38, color: colors.onSurfaceVariant),
                  const SizedBox(height: 9),
                  const Text('还没有创建歌单'),
                  const SizedBox(height: 5),
                  Text(
                    '创建歌单后，可以在音乐播放列表中将歌曲加入歌单。',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          )
        else
          ..._playlists.map((playlist) => Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.queue_music_rounded),
                  ),
                  title: Text(playlist['name'] as String),
                  subtitle: Text(
                    '${(playlist['trackIds'] as List).length} 首歌曲',
                  ),
                  onTap: () => _openPlaylist(playlist),
                  trailing: PopupMenuButton<String>(
                    tooltip: '歌单操作',
                    onSelected: (value) {
                      if (value == 'delete') _deletePlaylist(playlist);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('删除歌单'),
                      ),
                    ],
                  ),
                ),
              )),
        const SizedBox(height: 20),
        Card(
          child: ListTile(
            leading: const Icon(Icons.manage_accounts_outlined),
            title: const Text('账号与个人资料'),
            subtitle: const Text('登录、账号信息与个人资料设置。'),
            trailing: const Icon(Icons.chevron_right),
            onTap: widget.onOpenAccount,
          ),
        ),
        const Text('个人中心',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        const Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.favorite_border),
                title: Text('我的收藏'),
                subtitle: Text('收藏内容将在这里统一管理。'),
              ),
              Divider(height: 1),
              ListTile(
                leading: Icon(Icons.mic_none),
                title: Text('我的作品'),
                subtitle: Text('管理已发布和投稿中的作品。'),
              ),
              Divider(height: 1),
              ListTile(
                leading: Icon(Icons.emoji_events_outlined),
                title: Text('等级与成就'),
                subtitle: Text('查看创作与社区成长记录。'),
              ),
            ],
          ),
        ),
      ],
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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (OfficialEasterEgg.tryConsume(context, _controller.text, clearInput: _controller.clear)) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('新建歌单'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 30,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(hintText: '输入歌单名称'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('创建'),
        ),
      ],
    );
  }
}