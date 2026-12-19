import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class ExternalMusicLink {
  const ExternalMusicLink({required this.id, required this.title, required this.url, required this.provider, required this.addedAt});
  final String id, title, url, provider;
  final int addedAt;
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'url': url, 'provider': provider, 'addedAt': addedAt};
  factory ExternalMusicLink.fromJson(Map<String, dynamic> json) => ExternalMusicLink(
    id: json['id'] as String,
    title: json['title'] as String? ?? '未命名歌曲',
    url: json['url'] as String,
    provider: json['provider'] as String? ?? '其他平台',
    addedAt: (json['addedAt'] as num?)?.toInt() ?? 0,
  );
}

class MusicLinkHubPage extends StatefulWidget {
  const MusicLinkHubPage({super.key});
  @override
  State<MusicLinkHubPage> createState() => _MusicLinkHubPageState();
}

/// Returns true only for an HTTPS URL without embedded credentials.
bool isSafeExternalMusicUri(Uri uri) =>
    uri.scheme.toLowerCase() == 'https' &&
    uri.host.isNotEmpty &&
    uri.userInfo.isEmpty;

/// Match provider domains on label boundaries. A lookalike such as
/// "kugou.com.attacker.example" must never be identified as Kugou.
String musicProviderForUri(Uri uri) {
  final host = uri.host.toLowerCase();
  bool isDomainOrSubdomain(String domain) =>
      host == domain || host.endsWith('.$domain');

  if (isDomainOrSubdomain('qq.com')) return 'QQ音乐';
  if (isDomainOrSubdomain('163.com')) return '网易云音乐';
  if (isDomainOrSubdomain('kugou.com')) return '酷狗音乐';
  if (isDomainOrSubdomain('kuwo.cn')) return '酷我音乐';
  // Douyin and Soda Music are not interchangeable services.
  return '其他平台';
}

class _MusicLinkHubPageState extends State<MusicLinkHubPage> {
  static const _storageKey = 'rongyin.external_music_links.v1';
  static const _providers = ['QQ音乐', '网易云音乐', '酷狗音乐', '酷我音乐', '汽水音乐'];
  final _urlController = TextEditingController();
  final _titleController = TextEditingController();
  final List<ExternalMusicLink> _links = [];
  bool _loading = true;
  String? _error, _notice;

  @override
  void initState() { super.initState(); _loadLinks(); }
  @override
  void dispose() { _urlController.dispose(); _titleController.dispose(); super.dispose(); }

  Future<void> _loadLinks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          var skipped = 0;
          for (final item in decoded) {
            if (item is! Map) {
              skipped++;
              continue;
            }
            try {
              _links.add(
                ExternalMusicLink.fromJson(Map<String, dynamic>.from(item)),
              );
            } catch (_) {
              skipped++;
            }
          }
          if (skipped > 0) {
            _error = '有 $skipped 条旧收藏数据无法读取，其他有效收藏已保留。';
          }
        } else {
          _error = '外部音乐收藏数据格式异常。';
        }
      }
    } catch (error) { _error = '读取外部音乐收藏失败：$error'; }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveLinks() async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(_storageKey,
      jsonEncode(_links.map((item) => item.toJson()).toList()));
    if (!ok) throw StateError('设备未能保存外部音乐收藏。');
  }

  Future<void> _addLink() async {
    final uri = Uri.tryParse(_urlController.text.trim());
    if (uri == null || !isSafeExternalMusicUri(uri)) {
      setState(() => _error = '请粘贴有效的 HTTPS 音乐分享链接，且链接中不能包含账号密码。');
      return;
    }
    final url = uri.normalizePath().toString();
    if (_links.any((item) => item.url == url)) {
      setState(() => _error = '这条音乐链接已经收藏过了。');
      return;
    }
    final provider = musicProviderForUri(uri);
    final typedTitle = _titleController.text.trim();
    final item = ExternalMusicLink(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: typedTitle.isEmpty ? '$provider · 外部音乐' : typedTitle,
      url: url, provider: provider, addedAt: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() { _links.insert(0, item); _error = null; _notice = null; });
    try {
      await _saveLinks();
      if (!mounted) return;
      _urlController.clear();
      _titleController.clear();
      setState(() => _notice = '已添加。当前保存的是原平台链接，不是音频文件。');
    } catch (error) {
      _links.removeWhere((link) => link.id == item.id);
      if (mounted) setState(() => _error = '保存失败：$error');
    }
  }

  Future<void> _openLink(ExternalMusicLink item) async {
    final uri = Uri.tryParse(item.url);
    if (uri == null || !isSafeExternalMusicUri(uri)) {
      if (mounted) setState(() => _error = '这条旧收藏不是安全的 HTTPS 链接，请重新添加。');
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) setState(() => _error = '无法打开原平台链接。');
    } catch (error) { if (mounted) setState(() => _error = '打开链接失败：$error'); }
  }

  Future<void> _removeLink(ExternalMusicLink item) async {
    final index = _links.indexWhere((link) => link.id == item.id);
    if (index < 0) return;
    setState(() { _links.removeAt(index); _error = null; });
    try { await _saveLinks(); }
    catch (error) {
      _links.insert(index, item);
      if (mounted) setState(() => _error = '删除失败，已恢复列表：$error');
    }
  }

  void _showProviderStatus(String provider) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('$provider账号连接'),
        content: const Text(
          '当前版本尚未接入该平台经过官方授权的收藏读取／写入接口，因此不会要求你输入平台密码，也不会显示虚假的连接成功状态。\n\n'
          '只有在官方 OAuth 或等效授权接口、平台许可及必要审核具备后，才会开放真实同步。外部链接收藏不受影响。',
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('知道了'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('跨平台音乐中心')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [Icon(Icons.link_rounded), SizedBox(width: 8),
                Text('智能链接导入', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))]),
              const SizedBox(height: 8),
              Text('粘贴其他音乐平台的分享链接。绒音会识别常见来源并保存为外部音乐条目；无法合法获取音频时，也能从这里跳转回原平台。',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
              const SizedBox(height: 14),
              TextField(controller: _urlController, keyboardType: TextInputType.url,
                decoration: const InputDecoration(labelText: '音乐分享链接', hintText: 'https://…', prefixIcon: Icon(Icons.link))),
              const SizedBox(height: 10),
              TextField(controller: _titleController,
                decoration: const InputDecoration(labelText: '歌曲名称（可选）', hintText: '不填写时使用平台来源作为默认名称', prefixIcon: Icon(Icons.music_note))),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: _addLink, icon: const Icon(Icons.add_link), label: const Text('添加到我的音乐库'))),
              if (_notice != null) ...[const SizedBox(height: 10), Text(_notice!, style: TextStyle(color: scheme.primary, fontSize: 12))],
              if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: TextStyle(color: scheme.error, fontSize: 12))],
            ]),
          )),
          const SizedBox(height: 18),
          const Text('平台账号同步', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('真实收藏同步需要平台官方授权。当前不收集第三方账号密码。',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
          const SizedBox(height: 8),
          Card(child: Column(children: [
            for (var i = 0; i < _providers.length; i++) ...[
              ListTile(
                leading: CircleAvatar(backgroundColor: scheme.primaryContainer,
                  child: Icon(Icons.library_music, color: scheme.primary)),
                title: Text(_providers[i]), subtitle: const Text('等待官方授权接口接入'),
                trailing: TextButton(onPressed: () => _showProviderStatus(_providers[i]), child: const Text('了解')),
              ),
              if (i != _providers.length - 1) const Divider(height: 1, indent: 16, endIndent: 16),
            ],
          ])),
          const SizedBox(height: 18),
          Row(children: [
            const Expanded(child: Text('外部音乐收藏', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            Text('${_links.length} 条', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
          ]),
          const SizedBox(height: 8),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (_links.isEmpty)
            Card(child: Padding(padding: const EdgeInsets.all(22), child: Column(children: [
              Icon(Icons.library_music_outlined, size: 32, color: scheme.onSurfaceVariant),
              const SizedBox(height: 8), const Text('还没有外部音乐链接'),
              const SizedBox(height: 4),
              Text('添加分享链接后，它们会出现在这里。',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
            ])))
          else
            Card(child: Column(children: [
              for (var i = 0; i < _links.length; i++) ...[
                ListTile(
                  leading: CircleAvatar(backgroundColor: scheme.secondaryContainer,
                    child: Icon(Icons.open_in_new, color: scheme.secondary)),
                  title: Text(_links[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${_links[i].provider} · 外部链接', maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => _openLink(_links[i]),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) async {
                      final item = _links[i];
                      if (value == 'copy') {
                        await Clipboard.setData(ClipboardData(text: item.url));
                        if (mounted) setState(() => _notice = '已复制原平台链接。');
                      } else if (value == 'delete') { await _removeLink(item); }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'copy', child: Text('复制链接')),
                      PopupMenuItem(value: 'delete', child: Text('移除收藏')),
                    ],
                  ),
                ),
                if (i != _links.length - 1) const Divider(height: 1, indent: 16, endIndent: 16),
              ],
            ])),
          const SizedBox(height: 14),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.verified_user_outlined), const SizedBox(width: 10),
              Expanded(child: Text('用户始终掌控同步范围。绒音不会索取第三方平台密码，不绕过会员限制、DRM 或平台访问控制；外部链接不会被伪装成本地音频。',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12))),
            ],
          ))),
        ],
      ),
    );
  }
}
