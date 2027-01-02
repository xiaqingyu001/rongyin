import 'package:material_ui/material_ui.dart';

import '../visual/visual_settings_controller.dart';
import '../visual/visual_settings_page.dart';
import 'app_legal_page.dart';

class AppSettingsPage extends StatelessWidget {
  const AppSettingsPage({required this.visualSettings, super.key});

  final VisualSettingsController visualSettings;

  void _open(BuildContext context, Widget page) {
    final theme = Theme.of(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Theme(data: theme, child: page),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('偏好设置',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Card(
            child: ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('外观与效果'),
              subtitle: const Text('主题、动态效果、重力感应与窗口蒙版'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(context, VisualSettingsPage(settings: visualSettings)),
            ),
          ),
          const SizedBox(height: 14),
          const Text('协议与隐私',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('隐私政策'),
                  subtitle: const Text('了解数据处理、设备权限与第三方服务'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(context, const AppLegalPage(document: LegalDocument.privacy)),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('用户服务协议'),
                  subtitle: const Text('了解使用规则、内容责任与服务边界'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(context, const AppLegalPage(document: LegalDocument.terms)),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.extension_outlined),
                  title: const Text('第三方服务说明'),
                  subtitle: const Text('音乐平台、SDK 与外部服务接入说明'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(context, const AppLegalPage(document: LegalDocument.thirdParty)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('关于绒音'),
              subtitle: const Text('版本信息与测试版说明'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: '绒音',
                applicationVersion: 'Beat 测试版',
                applicationLegalese: '绒音仍处于测试阶段，功能和服务范围可能调整。',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
