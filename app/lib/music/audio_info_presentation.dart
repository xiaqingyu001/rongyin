import 'package:material_ui/material_ui.dart';

String audioInfoSummary(Map<String, dynamic>? info, int fileSize) {
  if (info == null) return _formatAudioFileSize(fileSize);
  final parts = <String>[];
  final rate = info['sampleRate'];
  final channels = info['channels'];
  final depth = info['bitDepth'];
  if (rate is num) parts.add('${(rate / 1000).toStringAsFixed(1)} kHz');
  if (depth is num) parts.add('${depth.toInt()} bit');
  if (channels is num) {
    parts.add(channels.toInt() == 1 ? '单声道' : '${channels.toInt()} 声道');
  }
  final format = info['format'];
  if (format is String && format.isNotEmpty) parts.insert(0, format);
  return parts.isEmpty ? _formatAudioFileSize(fileSize) : parts.join(' · ');
}

String _formatAudioFileSize(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

AlertDialog buildAudioInfoDialog(BuildContext context, Map<String, dynamic>? info) {
  if (info == null) {
    return AlertDialog(
      title: const Text('音频信息'),
      content: const Text('当前没有可用的音频技术信息。可以重新导入该文件以尝试识别。'),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('关闭'))],
    );
  }

  String value(String key, [String suffix = '']) {
    final raw = info[key];
    return raw == null ? '无法确认' : '$raw$suffix';
  }

  final durationMs = info['durationMs'];
  final duration = durationMs is num
      ? '${(durationMs / 60000).floor()}:${((durationMs / 1000).floor() % 60).toString().padLeft(2, '0')}'
      : '无法确认';
  final warnings = (info['warnings'] as List?)?.whereType<String>().toList() ?? const <String>[];

  Widget row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(children: [
      SizedBox(width: 72, child: Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey))),
      Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
    ]),
  );

  return AlertDialog(
    title: const Text('音频技术信息'),
    content: SingleChildScrollView(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        row('格式', value('format')),
        row('时长', duration),
        row('采样率', value('sampleRate', ' Hz')),
        row('位深', value('bitDepth', ' bit')),
        row('声道', value('channels')),
        row('码率', value('bitrateKbps', ' kbps')),
        row('标题', value('title')),
        row('艺人', value('artist')),
        row('专辑', value('album')),
        if (warnings.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('识别说明', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          ...warnings.map((warning) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('• $warning', style: const TextStyle(fontSize: 12)),
          )),
        ],
      ],
    )),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('关闭'))],
  );
}
