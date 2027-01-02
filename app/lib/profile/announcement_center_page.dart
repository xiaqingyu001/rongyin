import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _AnnouncementCategory { update, maintenance, activity, safety }

extension on _AnnouncementCategory {
  String get label => switch (this) {
    _AnnouncementCategory.update => '版本更新',
    _AnnouncementCategory.maintenance => '维护通知',
    _AnnouncementCategory.activity => '活动公告',
    _AnnouncementCategory.safety => '安全与规则',
  };

  IconData get icon => switch (this) {
    _AnnouncementCategory.update => Icons.system_update_alt,
    _AnnouncementCategory.maintenance => Icons.build_outlined,
    _AnnouncementCategory.activity => Icons.celebration_outlined,
    _AnnouncementCategory.safety => Icons.shield_outlined,
  };
}

class _Announcement {
  const _Announcement({
    required this.id,
    required this.title,
    required this.summary,
    required this.body,
    required this.category,
    required this.publishedAt,
    this.pinned = false,
    this.important = false,
  });

  final String id;
  final String title;
  final String summary;
  final String body;
  final _AnnouncementCategory category;
  final DateTime publishedAt;
  final bool pinned;
  final bool important;
}

// Temporary local fixtures. Replace with the announcement API when the
// unified backend is ready; these are explicitly labelled as demo content.
final _demoAnnouncements = <_Announcement>[
  _Announcement(
    id: 'demo-welcome-20261226',
    title: '绒音公告中心（测试演示）',
    summary: '公告入口与阅读记录已加入前端测试版本。',
    body: '这里是绒音公告中心的前端演示内容。当前公告由应用本地提供，不代表服务器已发布正式公告。\n\n后续接入统一后端后，这里将展示版本更新、维护通知、活动公告以及安全与规则公告，并支持公告历史与跨设备同步。',
    category: _AnnouncementCategory.update,
    publishedAt: DateTime(2026, 12, 26),
    pinned: true,
    important: true,
  ),
  _Announcement(
    id: 'demo-library-20261226',
    title: '曲库功能建设说明',
    summary: '本地音乐库优先完善，在线曲库将分阶段接入。',
    body: '绒音将优先完善本地音乐导入、播放、歌单、收藏与历史记录。原创音乐投稿和正版授权曲库将在后续阶段逐步建设。\n\n本条为前端演示公告，正式内容以后端发布为准。',
    category: _AnnouncementCategory.update,
    publishedAt: DateTime(2026, 12, 26),
  ),
  _Announcement(
    id: 'demo-safety-20261226',
    title: '社区内容与版权提示',
    summary: '请仅分享自己创作或已获得合法授权的音乐作品。',
    body: '上传或分享作品前，请确认自己拥有相应权利或已取得明确授权。社区内容仍需遵守适用法律法规及平台规则。\n\n本条为前端演示公告，正式规则以后端发布版本为准。',
    category: _AnnouncementCategory.safety,
    publishedAt: DateTime(2026, 12, 26),
  ),
];

class AnnouncementCenterPage extends StatefulWidget {
  const AnnouncementCenterPage({super.key});

  @override
  State<AnnouncementCenterPage> createState() => _AnnouncementCenterPageState();
}

class _AnnouncementCenterPageState extends State<AnnouncementCenterPage> {
  static const _readKey = 'rongyin.announcements.read.v1';
  Set<String> _readIds = <String>{};
  _AnnouncementCategory? _filter;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadReadState();
  }

  Future<void> _loadReadState() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _readIds = (prefs.getStringList(_readKey) ?? const <String>[]).toSet();
      _loading = false;
    });
  }

  Future<void> _markRead(String id) async {
    if (_readIds.contains(id)) return;
    final updated = {..._readIds, id};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_readKey, updated.toList());
    if (!mounted) return;
    setState(() => _readIds = updated);
  }

  Future<void> _markAllNormalRead() async {
    final normalUnread = _demoAnnouncements
        .where((item) => !item.important && !_readIds.contains(item.id))
        .map((item) => item.id)
        .toSet();
    if (normalUnread.isEmpty) return;

    final updated = {..._readIds, ...normalUnread};
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setStringList(_readKey, updated.toList());
    if (!saved) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已读状态保存失败，请稍后重试。')),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _readIds = updated);
    final protectedCount = _demoAnnouncements
        .where((item) => item.important && !_readIds.contains(item.id))
        .length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          protectedCount > 0
              ? '普通公告已全部标记为已读，仍有 $protectedCount 条重要公告待确认。'
              : '普通公告已全部标记为已读。',
        ),
      ),
    );
  }

  Future<void> _openAnnouncement(_Announcement item) async {
    if (!item.important) {
      await _markRead(item.id);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _AnnouncementDetailPage(announcement: item),
        ),
      );
      return;
    }

    final acknowledged = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _AnnouncementDetailPage(announcement: item),
      ),
    );
    if (acknowledged == true && mounted) {
      await _markRead(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final items = _demoAnnouncements.where((item) =>
      _filter == null || item.category == _filter
    ).toList()
      ..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return b.publishedAt.compareTo(a.publishedAt);
      });
    final unreadCount = _demoAnnouncements
        .where((item) => !_readIds.contains(item.id))
        .length;
    final normalUnreadCount = _demoAnnouncements
        .where((item) => !item.important && !_readIds.contains(item.id))
        .length;
    final protectedUnreadCount = unreadCount - normalUnreadCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('公告中心'),
        actions: [
          if (normalUnreadCount > 0)
            TextButton.icon(
              onPressed: _loading ? null : _markAllNormalRead,
              icon: const Icon(Icons.done_all, size: 18),
              label: const Text('一键已读'),
            ),
          if (unreadCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  protectedUnreadCount > 0
                      ? '未读 $unreadCount · 重要 $protectedUnreadCount'
                      : '未读 $unreadCount',
                  style: TextStyle(color: colors.primary, fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.campaign_outlined, color: colors.primary, size: 26),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('公告中心 · 前端测试',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                        SizedBox(height: 4),
                        Text('以下为本地演示内容，尚未连接公告服务器。正式公告接入后将在这里同步显示。'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip('全部', null),
                const SizedBox(width: 8),
                for (final category in _AnnouncementCategory.values) ...[
                  _filterChip(category.label, category),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: Text('当前分类暂无公告。')),
            )
          else
            for (final item in items)
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor: colors.primaryContainer,
                    child: Icon(item.category.icon, color: colors.primary),
                  ),
                  title: Row(
                    children: [
                      if (item.pinned) ...[
                        const Icon(Icons.push_pin, size: 14, color: Colors.orange),
                        const SizedBox(width: 4),
                      ],
                      if (!_readIds.contains(item.id))
                        Container(
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      Expanded(
                        child: Text(item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: _readIds.contains(item.id)
                                ? FontWeight.w500 : FontWeight.w800,
                          )),
                      ),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
                        if (item.important) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.priority_high, size: 14, color: colors.error),
                              const SizedBox(width: 3),
                              Text(
                                '重要公告 · 需单独确认',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colors.error,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 7),
                        Text('${item.category.label} · ${_formatDate(item.publishedAt)} · ${_readIds.contains(item.id) ? '已读' : '未读'}',
                          style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openAnnouncement(item),
                ),
              ),
          const SizedBox(height: 12),
          Text('演示公告仅用于检查前端布局和交互，不代表正式运营通知。',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _filterChip(String label, _AnnouncementCategory? category) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == category,
      onSelected: (_) => setState(() => _filter = category),
    );
  }
}

class _AnnouncementDetailPage extends StatelessWidget {
  const _AnnouncementDetailPage({required this.announcement});

  final _Announcement announcement;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('公告详情')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                avatar: Icon(announcement.category.icon, size: 16),
                label: Text(announcement.category.label),
              ),
              if (announcement.pinned)
                const Chip(avatar: Icon(Icons.push_pin, size: 16), label: Text('置顶')),
              const Chip(label: Text('演示内容')),
            ],
          ),
          const SizedBox(height: 14),
          Text(announcement.title,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(_formatDate(announcement.publishedAt),
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13)),
          const Divider(height: 28),
          Text(announcement.summary,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 18),
          SelectableText(announcement.body,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.75)),
          const SizedBox(height: 28),
          if (announcement.important) ...[
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('我已阅读并确认'),
            ),
            const SizedBox(height: 8),
            Text(
              '重要公告不会被一键已读覆盖，需在阅读详情后单独确认。',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          Text('本公告为本地演示数据，服务器公告接入后将以正式发布内容为准。',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12)),
        ],
      ),
    );
  }
}

String _formatDate(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
