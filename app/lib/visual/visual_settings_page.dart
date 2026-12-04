import 'package:material_ui/material_ui.dart';

import 'visual_settings_controller.dart';
import 'rongyin_modal.dart';

class VisualSettingsPage extends StatelessWidget {
  const VisualSettingsPage({required this.settings, super.key});

  final VisualSettingsController settings;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('外观与效果')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              '把绒音调整成你喜欢的样子。',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              '设置会保存在当前设备。重力感应数据只用于本机背景视差，不会上传。',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('主题', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'dark', label: Text('纯黑'), icon: Icon(Icons.dark_mode_outlined)),
                        ButtonSegment(value: 'light', label: Text('纯白'), icon: Icon(Icons.light_mode_outlined)),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (value) => settings.setThemeMode(value.first),
                    ),
                  ],
                ),
              ),
            ),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.auto_awesome),
                    title: const Text('流星雨'),
                    subtitle: const Text('背景流星动画'),
                    value: settings.meteorEnabled,
                    onChanged: settings.setMeteorEnabled,
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  SwitchListTile(
                    secondary: const Icon(Icons.blur_on),
                    title: const Text('星点视差'),
                    subtitle: const Text('根据设备倾斜产生轻微位移'),
                    value: settings.parallaxEnabled,
                    onChanged: settings.setParallaxEnabled,
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  SwitchListTile(
                    secondary: const Icon(Icons.screen_rotation_alt),
                    title: const Text('重力感应'),
                    subtitle: Text(settings.motionStatus),
                    value: settings.motionEnabled,
                    onChanged: settings.setMotionEnabled,
                  ),
                  if (settings.motionEnabled && !settings.hasSensorData && !settings.reduceMotion)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 16, bottom: 10),
                        child: TextButton.icon(
                          onPressed: settings.retryMotionSensor,
                          icon: const Icon(Icons.refresh),
                          label: const Text('重新检测传感器'),
                        ),
                      ),
                    ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  SwitchListTile(
                    secondary: const Icon(Icons.accessibility_new),
                    title: const Text('减少动态效果'),
                    subtitle: const Text('暂停流星动画与传感器响应，降低动态刺激和耗电'),
                    value: settings.reduceMotion,
                    onChanged: settings.setReduceMotion,
                  ),
                ],
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('统一窗口蒙版', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    const Text('开启后，使用绒音统一弹窗组件的窗口将显示半透明遮罩与背景模糊。'),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('启用蒙版效果'),
                      subtitle: Text(settings.maskEnabled ? '已开启' : '当前关闭'),
                      value: settings.maskEnabled,
                      onChanged: settings.setMaskEnabled,
                    ),
                    const SizedBox(height: 4),
                    FilledButton.icon(
                      onPressed: () => showRongYinMaskPreview(context, settings),
                      icon: const Icon(Icons.layers_outlined),
                      label: const Text('预览蒙版效果'),
                    ),
                  ],
                ),
              ),
            ),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.privacy_tip_outlined),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '隐私说明：绒音只在你开启重力感应时读取设备加速度数据，用于背景视觉效果。关闭后会停止传感器监听并清除当前位移数据。',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showRongYinMaskPreview(
  BuildContext context,
  VisualSettingsController settings,
) async {
  await showRongYinDialog<void>(
    context: context,
    maskEnabled: settings.maskEnabled,
    builder: (dialogContext) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Material(
        color: Theme.of(dialogContext).colorScheme.surface,
        elevation: 24,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.layers_outlined, size: 32),
              const SizedBox(height: 14),
              const Text(
                '统一蒙版预览',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 9),
              Text(
                settings.maskEnabled
                    ? '蒙版已开启：这里展示背景模糊、半透明遮罩与轻量过渡动画。'
                    : '蒙版当前关闭：开启设置后重新预览，即可看到背景模糊与半透明遮罩。',
              ),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('关闭'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
