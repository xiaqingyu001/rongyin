import 'package:material_ui/material_ui.dart';

import 'user_auth_service.dart';
import 'user_profile.dart';
import '../profile/app_legal_page.dart';

/// Public user account entry. This remains separate from administrator login.
class UserAuthPage extends StatefulWidget {
  const UserAuthPage({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  State<UserAuthPage> createState() => _UserAuthPageState();
}

class _UserAuthPageState extends State<UserAuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _usernameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  late final UserAuthService _authService;

  bool _registerMode = false;
  bool _obscurePassword = true;
  bool _busy = false;
  RongYinUserProfile? _profile;
  String? _message;

  @override
  void initState() {
    super.initState();
    _authService = UserAuthService();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final profile = await _authService.restoreProfile();
      if (mounted && profile != null) setState(() => _profile = profile);
    } on UserAuthException catch (error) {
      if (mounted) setState(() => _message = error.message);
    }
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _usernameController.dispose();
    _displayNameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _authService.close();
    super.dispose();
  }

  void _switchMode(bool register) {
    setState(() {
      _registerMode = register;
      _message = null;
    });
    _formKey.currentState?.reset();
  }

  void _openLegal(LegalDocument document) {
    final theme = Theme.of(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Theme(
          data: theme,
          child: AppLegalPage(document: document),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final profile = _registerMode
          ? await _authService.register(
              username: _usernameController.text,
              displayName: _displayNameController.text,
              password: _passwordController.text,
            )
          : await _authService.login(
              identifier: _identifierController.text,
              password: _passwordController.text,
            );
      if (!mounted) return;
      _passwordController.clear();
      _confirmPasswordController.clear();
      setState(() => _profile = profile);
    } on UserAuthException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) setState(() => _message = '操作失败，请稍后重试。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    await _authService.logout();
    if (!mounted) return;
    setState(() {
      _profile = null;
      _busy = false;
      _message = '已退出当前账号。';
    });
  }

  String? _validateUsername(String? value) {
    final username = value?.trim() ?? '';
    if (!RegExp(r'^[A-Za-z0-9_]{3,24}$').hasMatch(username)) {
      return '用户名须为 3–24 位字母、数字或下划线。';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if ((value ?? '').length < 8) return '密码至少需要 8 个字符。';
    if ((value ?? '').length > 128) return '密码长度不能超过 128 个字符。';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final profile = _profile;
    return Scaffold(
      appBar: AppBar(
        title: const Text('绒音账号'),
        leading: IconButton(
          tooltip: '关闭账号页面',
          onPressed: widget.onClose,
          icon: const Icon(Icons.close),
        ),
        actions: [
          if (profile != null)
            TextButton(
              onPressed: _busy ? null : _logout,
              child: const Text('退出登录'),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: profile == null
                      ? _buildAuthForm(colors)
                      : _buildProfile(profile, colors),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAuthForm(ColorScheme colors) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Center(child: RongYinAccountMark()),
          const SizedBox(height: 18),
          Text(
            _registerMode ? '加入绒音' : '欢迎来到绒音',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            _registerMode
                ? '创建账号，开始建立你的音乐空间。'
                : '登录后管理个人资料、创作与收藏。',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            runSpacing: 0,
            children: [
              TextButton(
                onPressed: () => _openLegal(LegalDocument.privacy),
                child: const Text('隐私政策'),
              ),
              TextButton(
                onPressed: () => _openLegal(LegalDocument.terms),
                child: const Text('用户服务协议'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('登录')),
              ButtonSegment(value: true, label: Text('注册')),
            ],
            selected: {_registerMode},
            onSelectionChanged: (selection) => _switchMode(selection.first),
          ),
          const SizedBox(height: 18),
          if (_registerMode) ...[
            TextFormField(
              controller: _usernameController,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: '用户名',
                hintText: '3–24 位字母、数字或下划线',
                prefixIcon: Icon(Icons.alternate_email),
              ),
              validator: _validateUsername,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _displayNameController,
              textInputAction: TextInputAction.next,
              maxLength: 32,
              decoration: const InputDecoration(
                labelText: '显示名称',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              validator: (value) {
                final name = value?.trim() ?? '';
                if (name.isEmpty) return '请填写显示名称。';
                if (name.runes.length > 32) return '显示名称最多 32 个字符。';
                return null;
              },
            ),
          ] else
            TextFormField(
              controller: _identifierController,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: '用户名',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (value) =>
                  (value?.trim().isEmpty ?? true) ? '请输入用户名。' : null,
            ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            enableSuggestions: false,
            autocorrect: false,
            textInputAction: _registerMode
                ? TextInputAction.next
                : TextInputAction.done,
            decoration: InputDecoration(
              labelText: '密码',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
                onPressed: () => setState(
                  () => _obscurePassword = !_obscurePassword,
                ),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: _validatePassword,
            onFieldSubmitted: (_) {
              if (!_registerMode && !_busy) _submit();
            },
          ),
          if (_registerMode) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmPasswordController,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: '确认密码',
                prefixIcon: Icon(Icons.lock_reset_outlined),
              ),
              validator: (value) => value != _passwordController.text
                  ? '两次输入的密码不一致。'
                  : null,
              onFieldSubmitted: (_) {
                if (!_busy) _submit();
              },
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!, style: TextStyle(color: colors.error)),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_registerMode ? '创建账号' : '登录'),
          ),
          const SizedBox(height: 14),
          Text(
            '账号凭据仅通过 HTTPS 发送，会话凭据保存在系统安全存储中。服务端尚未部署时，注册和登录不会伪造成功。',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfile(RongYinUserProfile profile, ColorScheme colors) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const RongYinAccountMark(),
        const SizedBox(height: 16),
        Text(
          profile.displayName,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text('@${profile.username}',
            style: TextStyle(color: colors.onSurfaceVariant)),
        const SizedBox(height: 14),
        if (profile.bio.isNotEmpty) Text(profile.bio),
        const SizedBox(height: 16),
        const Text('账号已登录。个人资料编辑、创作同步和收藏云同步将逐步接入。',
            textAlign: TextAlign.center),
      ],
    );
  }
}

class RongYinAccountMark extends StatelessWidget {
  const RongYinAccountMark({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Image.asset(
          'assets/branding/Image_1796301832534_707.jpg',
          width: 68,
          height: 68,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
