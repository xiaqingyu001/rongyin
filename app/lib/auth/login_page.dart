import 'package:material_ui/material_ui.dart';
import '../visual/visual_settings_controller.dart';
import 'admin_auth_service.dart';

typedef AdminAuthenticator = Future<String> Function(String adminKey);

class LoginPage extends StatefulWidget {
  const LoginPage({
    required this.settings,
    required this.onAuthenticated,
    this.authenticate,
    super.key,
  });
  final VisualSettingsController settings;
  final ValueChanged<String> onAuthenticated;
  final AdminAuthenticator? authenticate;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _keyController = TextEditingController();
  late final AdminAuthService _authService = AdminAuthService();
  bool _obscureKey = true;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _keyController.dispose();
    _authService.close();
    super.dispose();
  }

  Future<void> _login() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      setState(() => _message = '请输入管理员密钥。');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final token = await (widget.authenticate ?? _authService.login)(key);
      if (!mounted) return;
      _keyController.clear();
      widget.onAuthenticated(token);
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      setState(() => _message = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = '暂时无法连接登录服务，请稍后再试。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: _LoginBackdrop()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Card(
                    elevation: 0,
                    color: colors.surface.withValues(alpha: 0.94),
                    child: Padding(
                      padding: const EdgeInsets.all(26),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Icon(Icons.pets, size: 42, color: colors.onPrimaryContainer),
                          ),
                          const SizedBox(height: 18),
                          Text('欢迎回到绒音',
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 7),
                          Text('管理员专属入口',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
                          const SizedBox(height: 28),
                          const Align(alignment: Alignment.centerLeft, child: Text('管理员密钥')),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _keyController,
                            obscureText: _obscureKey,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) { if (!_busy) _login(); },
                            decoration: InputDecoration(
                              hintText: '输入管理员密钥',
                              prefixIcon: const Icon(Icons.key_outlined),
                              suffixIcon: IconButton(
                                tooltip: _obscureKey ? '显示密钥' : '隐藏密钥',
                                onPressed: () => setState(() => _obscureKey = !_obscureKey),
                                icon: Icon(_obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                              ),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                          if (_message != null) ...[
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(_message!, style: TextStyle(color: colors.error)),
                            ),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: FilledButton(
                              onPressed: _busy ? null : _login,
                              child: _busy
                                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Text('管理员登录'),
                            ),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: OutlinedButton.icon(
                              onPressed: null,
                              icon: const Icon(Icons.lock_outline),
                              label: const Text('注册暂未开放'),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            '目前仅开放管理员登录。注册功能暂时关闭，普通用户无法创建账号。',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginBackdrop extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: Theme.of(context).brightness == Brightness.dark
            ? const [Color(0xFF101522), Color(0xFF050609), Color(0xFF15101F)]
            : const [Color(0xFFEAF0FF), Color(0xFFF8F9FC), Color(0xFFF4ECFF)],
      ),
    ),
    child: Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.all(34),
        child: Icon(Icons.music_note, size: 150, color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.06)),
      ),
    ),
  );
}
