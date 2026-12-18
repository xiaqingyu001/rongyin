import 'package:material_ui/material_ui.dart';

import 'rongbao_provider_settings.dart';

class RongbaoProviderSettingsPage extends StatefulWidget {
  const RongbaoProviderSettingsPage({super.key});

  @override
  State<RongbaoProviderSettingsPage> createState() =>
      _RongbaoProviderSettingsPageState();
}

class _RongbaoProviderSettingsPageState
    extends State<RongbaoProviderSettingsPage> {
  final _store = RongbaoProviderSettingsStore();
  final _nameController = TextEditingController();
  final _urlController = TextEditingController();
  final _modelController = TextEditingController();
  final _keyController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _hasSavedKey = false;
  String? _error;
  String? _success;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _modelController.dispose();
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final config = await _store.loadConfig();
      final hasKey = await _store.hasApiKey();
      if (!mounted) return;
      if (config != null) {
        _nameController.text = config.providerName;
        _urlController.text = config.baseUrl;
        _modelController.text = config.model;
      }
      setState(() {
        _hasSavedKey = hasKey;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = '读取配置失败：$error';
          _loading = false;
        });
      }
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
      _success = null;
    });
    try {
      await _store.save(
        config: RongbaoProviderConfig(
          providerName: _nameController.text.trim(),
          baseUrl: _urlController.text.trim(),
          model: _modelController.text.trim(),
        ),
        apiKey: _keyController.text,
      );
      if (!mounted) return;
      setState(() {
        _hasSavedKey = true;
        _keyController.clear();
        _success = '配置已安全保存。返回聊天页面后即可使用。';
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('移除自定义模型配置？'),
        content: const Text('将删除本机保存的接口配置和 API Key。不会影响服务商账户本身。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _store.clear();
    if (!mounted) return;
    _keyController.clear();
    setState(() {
      _nameController.clear();
      _urlController.clear();
      _modelController.clear();
      _hasSavedKey = false;
      _success = '自定义模型配置已移除。';
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('绒宝模型接入')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Text(
                    '你可以自行配置兼容 Chat Completions 格式的模型服务。模型负责生成内容；绒音仍负责绒宝的角色设定、消息处理和界面展示。',
                    style: TextStyle(height: 1.5),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: '服务商名称',
                    hintText: '例如：我的模型服务',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'API 基础地址',
                    hintText: 'https://example.com/v1',
                    helperText: '填写基础地址，不要附加 /chat/completions；必须使用 HTTPS。',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _modelController,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: '模型名称',
                    hintText: '填写服务商提供的模型标识',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _keyController,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'API Key',
                    hintText: _hasSavedKey ? '已保存密钥；留空则保持不变' : '粘贴你自己的 API Key',
                    helperText: '密钥只保存在本机安全存储中，不会写入绒音普通配置文件。',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '隐私提示：启用后，你发送的消息和绒宝系统提示词会直接发送给你填写的模型服务商。请先确认该服务商的隐私政策与数据处理方式。API Key 也会用于向该服务商发起请求。',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: colors.error)),
                ],
                if (_success != null) ...[
                  const SizedBox(height: 12),
                  Text(_success!, style: TextStyle(color: colors.primary)),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? '正在保存……' : '保存并启用'),
                ),
                if (_hasSavedKey) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _saving ? null : _clear,
                    child: const Text('移除自定义配置'),
                  ),
                ],
              ],
            ),
    );
  }
}
