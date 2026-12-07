import 'package:material_ui/material_ui.dart';

/// Public user account entry. This UI is intentionally separate from the
/// administrator-only LoginPage; public account APIs are not deployed yet.
class UserAuthPage extends StatefulWidget {
  const UserAuthPage({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  State<UserAuthPage> createState() => _UserAuthPageState();
}

class _UserAuthPageState extends State<UserAuthPage> {
  bool _registerMode = false;
  bool _obscurePassword = true;

  void _showUnavailableMessage() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('普通用户账号服务尚未接入，目前可以先以游客身份体验绒音。'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('绒音账号'),
        leading: IconButton(
          tooltip: '关闭登录页面',
          onPressed: widget.onClose,
          icon: const Icon(Icons.close),
        ),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Center(
                        child: RongYinAccountMark(),
                      ),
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
                        _registerMode ? '创建账号，未来同步你的创作与收藏。' : '登录后管理个人资料、创作与收藏。',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 24),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('登录')),
                          ButtonSegment(value: true, label: Text('注册')),
                        ],
                        selected: {_registerMode},
                        onSelectionChanged: (selection) {
                          setState(() => _registerMode = selection.first);
                        },
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: '邮箱或用户名',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: '密码',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          ),
                        ),
                      ),
                      if (_registerMode) ...[
                        const SizedBox(height: 12),
                        const TextField(
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: '确认密码',
                            prefixIcon: Icon(Icons.lock_reset_outlined),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _showUnavailableMessage,
                        child: Text(_registerMode ? '创建账号' : '登录'),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '账号注册与登录服务正在接入中。当前页面不会保存密码，也不会伪造登录成功；你可以关闭此页面继续游客体验。',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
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
      child: Icon(
        Icons.pets_rounded,
        size: 38,
        color: Theme.of(context).colorScheme.onPrimaryContainer,
      ),
    );
  }
}
