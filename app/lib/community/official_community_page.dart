import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class OfficialCommunityPage extends StatelessWidget {
  const OfficialCommunityPage({super.key});

  static const _qqGroup = '476411229';
  static const _publicChannel = 'pd46635899';
  static const _verifiedChannel = 'pd45588483';

  Future<void> _copy(BuildContext context, String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label已复制，可前往 QQ 搜索加入。')),
    );
  }

  Widget _entry(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String value,
    required String audience,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: colors.primaryContainer,
                  child: Icon(icon, color: colors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text(audience, style: TextStyle(color: colors.primary, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(subtitle, style: TextStyle(color: colors.onSurfaceVariant)),
            const SizedBox(height: 8),
            SelectableText(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 0.4),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => _copy(context, value, title),
                icon: const Icon(Icons.copy_outlined, size: 18),
                label: const Text('复制号码 / 频道号'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('绒音官方社群')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: colors.primary),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('欢迎加入绒音社群。普通用户请使用普通用户入口；认证用户频道仅面向已完成绒音认证的用户。当前提供官方群号与频道号，复制后可在 QQ 内搜索。'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('普通用户', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          _entry(
            context,
            icon: Icons.groups_outlined,
            title: '绒音 QQ 用户群',
            subtitle: '普通用户交流与产品反馈',
            value: _qqGroup,
            audience: '面向所有普通用户',
          ),
          _entry(
            context,
            icon: Icons.forum_outlined,
            title: '绒音 APP 官方用户社区',
            subtitle: '腾讯频道号',
            value: _publicChannel,
            audience: '普通用户频道',
          ),
          const SizedBox(height: 12),
          const Text('认证用户', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          _entry(
            context,
            icon: Icons.verified_user_outlined,
            title: '绒音未来 V 号-权威认证版',
            subtitle: '腾讯频道号',
            value: _verifiedChannel,
            audience: '仅限已认证用户',
          ),
        ],
      ),
    );
  }
}
