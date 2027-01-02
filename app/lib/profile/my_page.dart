import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../music/music_playlist_events.dart';
import '../music/music_submission_page.dart';
import 'announcement_center_page.dart';
import 'app_settings_page.dart';
import 'external_music_sources_page.dart';
import '../visual/visual_settings_controller.dart';
import 'update_log_page.dart';

class MyPage extends StatefulWidget {
  const MyPage({required this.settings, this.onOpenAccount, super.key});

  final VisualSettingsController settings;
  final VoidCallback? onOpenAccount;

  @override
  State<MyPage> createState() => _MyPageState();
}

class _MyPageState extends State<MyPage> {
  static const _playlistsKey = 'rongyin.music.playlists.v1';
  static const _tracksKey = 'rongyin.music.tracks.v1';
  List<Map<String, dynamic>> _playlists = [];
  Map<String, Map<String, dynamic>> _tracks = {};
  Set<String> _favorites = {};
  List<LocalMusicSubmission> _works = [];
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
      final favorites = (prefs.getStringList('rongyin.music.favorites.v1') ?? const <String>[]).toSet();
      final works = await MusicSubmissionStore.load();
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
        _favorites = favorites;
        _works = works;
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

  void _pushThemedPage(Widget page) {
    final activeTheme = Theme.of(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Theme(data: activeTheme, child: page),
      ),
    );
  }

  void _openFavorites() {
    _pushThemedPage(
      _MyFavoritesPage(tracks: _tracks, favoriteIds: _favorites),
    );
  }

  void _openWorks() {
    _pushThemedPage(_MyWorksPage(items: _works));
  }

  void _openAchievements() {
    _pushThemedPage(
      _MyAchievementsPage(
        trackCount: _tracks.length,
        favoriteCount: _favorites.length,
        workCount: _works.length,
        playlistCount: _playlists.length,
      ),
    );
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

  void _openPlaylist(Map<String, dynamic> playlist) {
    final ids = playlist['trackIds'] as List<String>? ?? const <String>[];
    final tracks = ids
        .map((id) => _tracks[id])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
    _pushThemedPage(
      _MyPlaylistDetailPage(
        name: playlist['name'] as String? ?? '未命名歌单',
        tracks: tracks,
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
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onOpenAccount,
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colors.primaryContainer.withValues(alpha: 0.88),
                    colors.surfaceContainerHighest.withValues(alpha: 0.72),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 27,
                        backgroundColor: colors.surface.withValues(alpha: 0.72),
                        child: Icon(Icons.person_outline_rounded, color: colors.primary, size: 29),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('我的音乐空间',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 4),
                            Text('个人资料、收藏、作品与成就',
                              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(height: 1, color: colors.outline.withValues(alpha: 0.22)),
                  const SizedBox(height: 13),
                  Row(
                    children: [
                      _ProfileMetric(label: '本地歌曲', value: '${_tracks.length}', icon: Icons.music_note_rounded),
                      _ProfileMetric(label: '歌单', value: '${_playlists.length}', icon: Icons.queue_music_rounded),
                      _ProfileMetric(label: '收藏', value: '${_favorites.length}', icon: Icons.favorite_rounded),
                      _ProfileMetric(label: '作品', value: '${_works.length}', icon: Icons.mic_rounded),
                    ],
                  ),
                ],
              ),
            ),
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
            leading: const Icon(Icons.library_music_outlined),
            title: const Text('外部音乐平台'),
            subtitle: const Text('管理原平台歌单链接；账号授权与同步功能逐步接入。'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pushThemedPage(const ExternalMusicSourcesPage()),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('设置与隐私'),
            subtitle: const Text('应用设置、隐私政策、用户协议与第三方服务说明。'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pushThemedPage(AppSettingsPage(visualSettings: widget.settings)),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.campaign_outlined),
            title: const Text('公告中心'),
            subtitle: const Text('版本更新、维护通知、活动与规则公告。'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pushThemedPage(const AnnouncementCenterPage()),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.history_rounded),
            title: const Text('更新日志'),
            subtitle: const Text('查看绒音近期功能更新与稳定性修复记录。'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pushThemedPage(const UpdateLogPage()),
          ),
        ),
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
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.favorite_border),
                title: const Text('我的收藏'),
                subtitle: Text('已收藏 ${_favorites.length} 首本地歌曲'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openFavorites,
              ),
              Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.mic_none),
                title: const Text('我的作品'),
                subtitle: Text('${_works.length} 条本地作品草稿与投稿记录'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openWorks,
              ),
              Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.emoji_events_outlined),
                title: const Text('等级与成就'),
                subtitle: const Text('查看当前音乐活动统计与成长进度。'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openAchievements,
              ),
            ],
          ),
        ),
      ],
    );
  }
}



class _ProfileMetric extends StatelessWidget {
  const _ProfileMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 17, color: colors.primary),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 10, color: colors.onSurfaceVariant)),
        ],
      ),
    );
  }
}



class _MyPlaylistDetailPage extends StatelessWidget {
  const _MyPlaylistDetailPage({
    required this.name,
    required this.tracks,
  });

  final String name;
  final List<Map<String, dynamic>> tracks;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: tracks.isEmpty
          ? const Center(child: Text('这个歌单还没有歌曲。'))
          : ListView.separated(
              itemCount: tracks.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final track = tracks[index];
                return ListTile(
                  leading: const Icon(Icons.music_note_outlined),
                  title: Text(track['name'] as String? ?? '未命名歌曲'),
                );
              },
            ),
    );
  }
}

class _MyFavoritesPage extends StatelessWidget {
  const _MyFavoritesPage({required this.tracks, required this.favoriteIds});

  final Map<String, Map<String, dynamic>> tracks;
  final Set<String> favoriteIds;

  @override
  Widget build(BuildContext context) {
    final items = favoriteIds.map((id) => tracks[id]).whereType<Map<String, dynamic>>().toList();
    return Scaffold(
      appBar: AppBar(title: const Text('我的收藏')),
      body: items.isEmpty
          ? const Center(child: Text('还没有收藏本地歌曲。\n在音乐页面播放列表中可将歌曲加入收藏。', textAlign: TextAlign.center))
          : ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return ListTile(
                  leading: const Icon(Icons.music_note_rounded),
                  title: Text(item['name'] as String? ?? '未命名歌曲'),
                  subtitle: const Text('本地音乐收藏'),
                );
              },
            ),
    );
  }
}

class _MyWorksPage extends StatelessWidget {
  const _MyWorksPage({required this.items});

  final List<LocalMusicSubmission> items;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的作品')),
      body: items.isEmpty
          ? const Center(child: Text('还没有作品投稿或草稿。\n可以从音乐创作入口创建作品。', textAlign: TextAlign.center))
          : ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return ListTile(
                  leading: const Icon(Icons.album_outlined),
                  title: Text(item.title.isEmpty ? '未命名作品' : item.title),
                  subtitle: Text('${item.artist.isEmpty ? '未填写创作者' : item.artist} · ${musicSubmissionStatusLabel(item.status)}'),
                );
              },
            ),
    );
  }
}

class _MyAchievementsPage extends StatelessWidget {
  const _MyAchievementsPage({
    required this.trackCount,
    required this.favoriteCount,
    required this.workCount,
    required this.playlistCount,
  });

  final int trackCount;
  final int favoriteCount;
  final int workCount;
  final int playlistCount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final stats = [
      ('本地音乐', trackCount, Icons.library_music_outlined),
      ('音乐收藏', favoriteCount, Icons.favorite_border),
      ('作品记录', workCount, Icons.mic_none),
      ('已建歌单', playlistCount, Icons.queue_music_outlined),
    ];
    final achievements = [
      _LocalAchievement(
        title: '初次收藏',
        description: '收藏至少 1 首歌曲',
        icon: Icons.favorite,
        current: favoriteCount,
        target: 1,
      ),
      _LocalAchievement(
        title: '收藏爱好者',
        description: '收藏至少 10 首歌曲',
        icon: Icons.collections_bookmark_outlined,
        current: favoriteCount,
        target: 10,
      ),
      _LocalAchievement(
        title: '音乐收藏家',
        description: '收藏至少 50 首歌曲',
        icon: Icons.auto_awesome,
        current: favoriteCount,
        target: 50,
      ),
      _LocalAchievement(
        title: '创建第一张歌单',
        description: '创建至少 1 张歌单',
        icon: Icons.queue_music,
        current: playlistCount,
        target: 1,
      ),
      _LocalAchievement(
        title: '开始创作',
        description: '保存至少 1 条作品记录',
        icon: Icons.mic,
        current: workCount,
        target: 1,
      ),
      _LocalAchievement(
        title: '音乐积累',
        description: '本地音乐库达到 20 首',
        icon: Icons.library_music,
        current: trackCount,
        target: 20,
      ),
    ];
    final unlocked = achievements.where((item) => item.unlocked).length;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: const Text('等级与成就'),
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('本机成就进度',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(
                  '已解锁 $unlocked / ${achievements.length} 项',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: achievements.isEmpty ? 0 : unlocked / achievements.length,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 10),
                Text(
                  '成就根据当前设备中的音乐数据自动计算。更换设备或清除本地数据后，进度可能不同；云端账号成长系统尚未开放。',
                  style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text('活动统计',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        for (final stat in stats)
          Card(
            child: ListTile(
              leading: Icon(stat.$3),
              title: Text(stat.$1),
              trailing: Text(
                '${stat.$2}',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        const SizedBox(height: 14),
        const Text('成就徽章',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        for (final achievement in achievements)
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: achievement.unlocked
                    ? colors.primaryContainer
                    : colors.surfaceContainerHighest,
                child: Icon(
                  achievement.icon,
                  color: achievement.unlocked
                      ? colors.primary
                      : colors.onSurfaceVariant,
                ),
              ),
              title: Text(achievement.title),
              subtitle: Text(
                '${achievement.description} · ${achievement.current.clamp(0, achievement.target)}/${achievement.target}',
              ),
              trailing: achievement.unlocked
                  ? Icon(Icons.check_circle, color: colors.primary)
                  : const Icon(Icons.lock_outline),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocalAchievement {
  const _LocalAchievement({
    required this.title,
    required this.description,
    required this.icon,
    required this.current,
    required this.target,
  });

  final String title;
  final String description;
  final IconData icon;
  final int current;
  final int target;

  bool get unlocked => current >= target;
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
        onSubmitted: (_) =>
            Navigator.of(context).pop(_controller.text.trim()),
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