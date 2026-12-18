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
            Text(
              '支持跟随系统、固定浅色、固定深色和按时间自动切换。时间设置保存在本机；重力感应数据只用于背景视差，不会上传。',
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
                    DropdownButtonFormField<String>(
                      initialValue: settings.themeSelection,
                      decoration: const InputDecoration(labelText: '昼夜模式'),
                      items: const [
                        DropdownMenuItem(value: 'system', child: Text('跟随系统')),
                        DropdownMenuItem(value: 'light', child: Text('固定浅色 · 白天花园')),
                        DropdownMenuItem(value: 'dark', child: Text('固定深色 · 星空夜幕')),
                        DropdownMenuItem(value: 'schedule', child: Text('按时间自动切换')),
                      ],
                      onChanged: (value) {
                        if (value != null) settings.setThemeMode(value);
                      },
                    ),
                    if (settings.themeSelection == 'schedule') ...[
                      const SizedBox(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.wb_sunny_outlined),
                        title: const Text('白天开始时间'),
                        subtitle: const Text('到达此时间后切换为春日花园'),
                        trailing: Text(_themeTimeLabel(settings.dayStartMinutes)),
                        onTap: () async {
                          final current = settings.dayStartMinutes;
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
                          );
                          if (picked != null) settings.setScheduleTimes(dayStartMinutes: picked.hour * 60 + picked.minute);
                        },
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.nightlight_round),
                        title: const Text('黑夜开始时间'),
                        subtitle: const Text('到达此时间后切换为深空星夜'),
                        trailing: Text(_themeTimeLabel(settings.nightStartMinutes)),
                        onTap: () async {
                          final current = settings.nightStartMinutes;
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
                          );
                          if (picked != null) settings.setScheduleTimes(nightStartMinutes: picked.hour * 60 + picked.minute);
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            ThemeCustomizationPanel(settings: settings),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.verified_user_outlined),
                      SizedBox(width: 9),
                      Text('安全与隐私机制', style: TextStyle(fontWeight: FontWeight.bold)),
                    ]),
                    SizedBox(height: 8),
                    Text('本阶段先建立本地安全规则与状态处理：检测通过、明确拦截、需要确认、检测失败不会混为一谈。检测失败不会伪装成审核通过。'),
                    SizedBox(height: 8),
                    Text('背景图片导入暂未开放，因此当前没有实际图片检测器运行；未来接入时优先使用设备端检测，不会为了检测而静默上传图片或调用第三方云端服务。'),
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

class ThemeCustomizationPanel extends StatefulWidget {
  const ThemeCustomizationPanel({required this.settings, super.key});

  final VisualSettingsController settings;

  @override
  State<ThemeCustomizationPanel> createState() => _ThemeCustomizationPanelState();
}

class _ThemeCustomizationPanelState extends State<ThemeCustomizationPanel> {
  String _target = 'primary';
  double _hue = 260;
  double _saturation = 0.72;
  double _brightness = 0.78;

  Color get _selectedColor => switch (_target) {
        'surface' => widget.settings.surfaceColor,
        'text' => widget.settings.textColor,
        _ => widget.settings.primaryColor,
      };

  @override
  void initState() {
    super.initState();
    _syncFromColor(_selectedColor);
  }

  void _syncFromColor(Color color) {
    final hsv = HSVColor.fromColor(color);
    _hue = hsv.hue;
    _saturation = hsv.saturation;
    _brightness = hsv.value;
  }

  Future<void> _applyColor() async {
    await widget.settings.setCustomColor(
      _target,
      HSVColor.fromAHSV(1, _hue, _saturation, _brightness).toColor(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = _selectedColor;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('自定义颜色', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('选择要调整的颜色，再通过色相、饱和度和明度微调。更改会即时预览并保存在本机。'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _target,
              decoration: const InputDecoration(labelText: '调整项目'),
              items: const [
                DropdownMenuItem(value: 'primary', child: Text('主色 / 强调色')),
                DropdownMenuItem(value: 'surface', child: Text('页面底色')),
                DropdownMenuItem(value: 'text', child: Text('主要文字颜色')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _target = value;
                  _syncFromColor(_selectedColor);
                });
              },
            ),
            const SizedBox(height: 12),
            if (uiContrastRatio(widget.settings.textColor, widget.settings.surfaceColor) < 4.5)
              const Text(
                '提示：当前文字与页面底色的对比度偏低，可能影响阅读。建议调整文字颜色或底色。',
                style: TextStyle(color: Colors.orange),
              ),
            const SizedBox(height: 8),
            Row(children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Theme.of(context).colorScheme.outline),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text('#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}')),
            ]),
            _colorSlider('色相', _hue, 0, 360, (v) => setState(() => _hue = v)),
            _colorSlider('饱和度', _saturation, 0, 1, (v) => setState(() => _saturation = v)),
            _colorSlider('明度', _brightness, 0.05, 1, (v) => setState(() => _brightness = v)),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: _applyColor,
                child: const Text('应用颜色'),
              ),
            ),
            const Divider(height: 28),
            const Text('透明度', style: TextStyle(fontWeight: FontWeight.bold)),
            _opacitySlider('卡片与内容面板', 'card', widget.settings.cardOpacity),
            _opacitySlider('底部导航栏', 'navigation', widget.settings.navigationOpacity),
            _opacitySlider('播放器 / 底部面板', 'player', widget.settings.playerOpacity),
            _opacitySlider('弹窗蒙版', 'mask', widget.settings.maskOpacity),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: widget.settings.resetThemeCustomization,
                icon: const Icon(Icons.restart_alt),
                label: const Text('恢复默认颜色与透明度'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _colorSlider(String label, double value, double min, double max, ValueChanged<double> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(child: Text(label)),
          Text(value.toStringAsFixed(2)),
        ]),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          onChanged: (next) {
            onChanged(next);
            _applyColor();
          },
        ),
      ],
    );
  }

  Widget _opacitySlider(String label, String target, double value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(child: Text(label)),
          Text('${(value * 100).round()}%'),
        ]),
        Slider(
          value: value,
          min: target == 'mask' ? 0.15 : 0.25,
          max: target == 'mask' ? 0.85 : 1,
          onChanged: (next) => widget.settings.setOpacity(target, next),
        ),
      ],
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
    maskOpacity: settings.maskOpacity,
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


String _themeTimeLabel(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

double uiContrastRatio(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}
