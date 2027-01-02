import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores user-supplied external playlist links only.
/// This page does not authenticate with providers or fetch/play protected audio.
class ExternalMusicSourcesPage extends StatefulWidget {
  const ExternalMusicSourcesPage({super.key});

  @override
  State<ExternalMusicSourcesPage> createState() => _ExternalMusicSourcesPageState();
}

class _ExternalMusicSourcesPageState extends State<ExternalMusicSourcesPage> {
  static const _storageKey = 'rongyin.music.external_playlist_links.v1';
  final _controller = TextEditingController();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      final decoded = raw == null ? <dynamic>[] : jsonDecode(raw);
      final items = <Map<String, dynamic>>[];
      if (decoded is List) {
        for (final value in decoded) {
          if (value is! Map) continue;
          final url = value['url'];
          final platform = value['platform'];
          if (url is String && platform is String) {
            items.add({
              'url': url,
              'platform': platform,
              'addedAt': value['addedAt'] is int ? value['addedAt'] : 0,
            });
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '读取外部歌单失败：$error';
      });
    }
  }

  String? _platformFor(Uri uri) {
    final host = uri.host.toLowerCase();
    if (host == 'music.163.com' || host.endsWith('.music.163.com')) {
      return '网易云音乐';
    }
    if (host == 'y.qq.com' || host.endsWith('.y.qq.com') ||
        host == 'c.y.qq.com' || host.endsWith('.qq.com')) {
      return 'QQ 音乐';
    }
    if (host == 'www.kugou.com' || host.endsWith('.kugou.com')) {
      return '酷狗音乐';
    }
    if (host == 'www.kuwo.cn' || host.endsWith('.kuwo.cn')) {
      return '酷我音乐';
    }
    return null;
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(_storageKey, jsonEncode(_items));
    if (!ok) throw StateError('本地存储未接受数据');
  }

  Future<void> _addLink() async {
    final input = _controller.text.trim();
    final uri = Uri.tryParse(input);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      setState(() => _error = '请输入有效的 HTTPS 歌单链接。');
      return;
    }
    final platform = _platformFor(uri);
    if (platform == null) {
      setState(() => _error = '暂不识别该平台域名。目前支持网易云音乐、QQ 音乐、酷狗和酷我链接。');
      return;
    }
    if (_items.any((item) => item['url'] == uri.toString())) {
      setState(() => _error = '这个歌单链接已经添加过了。');
      return;
    }
    final updated = [
      ..._items,
      {
        'url': uri.toString(),
        'platform': platform,
        'addedAt': DateTime.now().millisecondsSinceEpoch,
      },
    ];
    try {
      final prefs = await SharedPreferences.getInstance();
      final ok = await prefs.setString(_storageKey, jsonEncode(updated));
      if (!ok) throw StateError('本地存储未接受数据');
      if (!mounted) return;
      setState(() {
        _items = updated;
        _controller.clear();
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('歌单链接已保存到本机。平台解析与账号授权功能仍在接入中。')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '保存失败：$error');
    }
  }

  Future<void> _removeAt(int index) async {
    final updated = [..._items]..removeAt(index);
    try {
      final prefs = await SharedPreferences.getInstance();
      final ok = await prefs.setString(_storageKey, jsonEncode(updated));
      if (!ok) throw StateError('本地存储未接受数据');
      if (mounted) setState(() => _items = updated);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('删除失败：$error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('外部音乐平台')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('导入平台歌单链接',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 7),
                  Text('粘贴你在原音乐平台复制的公开歌单链接。绒音会先在本机保存链接，后续接入平台允许的解析接口和授权流程。',
                    style: TextStyle(color: colors.onSurfaceVariant)),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _controller,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: '歌单链接',
                      hintText: 'https://…',
                      prefixIcon: Icon(Icons.link),
                    ),
                    onSubmitted: (_) => _addLink(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: TextStyle(color: colors.error)),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _addLink,
                      icon: const Icon(Icons.add_link),
                      label: const Text('保存歌单链接'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: colors.surfaceContainerLow,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text('当前为第一阶段入口：只识别平台域名并保存链接，不会登录第三方账号、读取歌单内容或播放平台音频。请勿在此粘贴密码、Cookie 或令牌。'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('已保存的歌单链接（${_items.length}）',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_loading)
            const Center(child: Padding(
              padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
          if (!_loading && _items.isEmpty)
            const Card(child: Padding(
              padding: EdgeInsets.all(22),
              child: Center(child: Text('还没有添加外部歌单链接。')))),
          for (var i = 0; i < _items.length; i++)
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.queue_music_outlined)),
                title: Text(_items[i]['platform'] as String),
                subtitle: Text(_items[i]['url'] as String,
                  maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: IconButton(
                  tooltip: '删除链接',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _removeAt(i),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
