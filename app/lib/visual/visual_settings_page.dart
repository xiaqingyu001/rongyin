import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'visual_settings_controller.dart';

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
              style: TextStyle(color: Colors.grey),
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
                    const Text('弹窗使用统一的半透明遮罩、背景模糊和轻量过渡动画。'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => showRongYinMaskPreview(context),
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

Future<void> showRongYinMaskPreview(BuildContext context) async {
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '关闭蒙版预览',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, animation, secondaryAnimation) => Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: ColoredBox(color: Colors.black.withValues(alpha: 0.58)),
              ),
            ),
          ),
          Center(
            child: SafeArea(
              child: Container(
                width: 360,
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 36, offset: Offset(0, 16)),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.layers_outlined, size: 30),
                    const SizedBox(height: 12),
                    const Text('统一蒙版预览', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text('背景模糊、透明遮罩、圆角面板与柔和过渡动画将作为统一弹窗规范。'),
                    const SizedBox(height: 18),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('关闭预览'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}
