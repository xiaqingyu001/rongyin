import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

class VideoAudioImportPage extends StatefulWidget {
  const VideoAudioImportPage({super.key});

  @override
  State<VideoAudioImportPage> createState() => _VideoAudioImportPageState();
}

class _VideoAudioImportPageState extends State<VideoAudioImportPage> {
  PlatformFile? _video;
  bool _picking = false;
  String? _error;

  static const _supportedContainers = <String>{
    'mp4', 'mov', 'm4v', 'webm', 'mkv', 'avi', '3gp',
  };

  String get _extension {
    final name = _video?.name ?? '';
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _pickVideo() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.video,
        allowMultiple: false,
        withData: false,
      );
      if (!mounted) return;
      if (result == null || result.files.isEmpty) {
        setState(() => _picking = false);
        return;
      }
      final file = result.files.single;
      final extension = file.extension?.toLowerCase() ?? '';
      if (!_supportedContainers.contains(extension)) {
        setState(() {
          _video = null;
          _error = '暂不支持 .$extension 容器。可尝试 MP4、MOV、WebM、MKV 等常见格式。';
          _picking = false;
        });
        return;
      }
      setState(() {
        _video = file;
        _picking = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '选择视频失败：$error';
        _picking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final foreground = Theme.of(context).colorScheme.onSurface;
    final muted = foreground.withValues(alpha: 0.68);
    final hasVideo = _video != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('视频转歌曲'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF25365F), Color(0xFF51406F)],
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.audio_file_rounded, color: Colors.white, size: 34),
                SizedBox(height: 14),
                Text(
                  '把视频里的声音，带进绒音',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  '导入你有权处理的视频，后续可提取音轨、试听、裁剪并保存为音乐作品。',
                  style: TextStyle(color: Color(0xFFE5E7F4), height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _picking ? null : _pickVideo,
            icon: _picking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.video_library_outlined),
            label: Text(_picking ? '正在打开文件选择器…' : '选择设备中的视频'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _NoticeCard(
              icon: Icons.error_outline,
              title: '无法导入',
              message: _error!,
              warning: true,
            ),
          ],
          if (hasVideo) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.movie_outlined),
                        SizedBox(width: 8),
                        Text('已选择视频', style: TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _video!.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text('容器格式：${_extension.toUpperCase()}', style: TextStyle(color: muted)),
                    Text('文件大小：${_formatSize(_video!.size)}', style: TextStyle(color: muted)),
                    const SizedBox(height: 14),
                    const _NoticeCard(
                      icon: Icons.hourglass_top_rounded,
                      title: '等待音轨检测能力接入',
                      message: '文件已选择，但当前版本尚未读取视频内部音轨，也没有生成音频文件。',
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          const Text('处理流程', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          const _ProcessStep(
            number: '01',
            title: '导入与格式识别',
            description: '选择视频并读取基础文件信息。',
            state: '当前阶段',
            active: true,
          ),
          const _ProcessStep(
            number: '02',
            title: '检测音轨并提取',
            description: '接入 Android MediaExtractor 与 iOS AVFoundation 后执行。',
            state: '待开发',
          ),
          const _ProcessStep(
            number: '03',
            title: '试听、波形与裁剪',
            description: '预览提取结果，调整片段起止位置。',
            state: '待开发',
          ),
          const _ProcessStep(
            number: '04',
            title: '保存为音乐作品',
            description: '选择输出格式并补充作品来源、署名与版权信息。',
            state: '待开发',
          ),
          const SizedBox(height: 18),
          const _NoticeCard(
            icon: Icons.verified_user_outlined,
            title: '版权与音质说明',
            message: '请仅导入你创作、拥有授权或有权处理的视频。此功能不会绕过 DRM 或其他访问限制。录屏音频可能包含环境声、通知声或失真，提取无法恢复原始工程音质。',
          ),
          const SizedBox(height: 12),
          const _NoticeCard(
            icon: Icons.auto_awesome_outlined,
            title: 'AI 来源标记',
            message: '后续可加入 AI 来源标记检测作为参考提示。检测结果不能单独证明作品来源；未检测到标记也不代表作品一定不是 AI 生成。',
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: null,
            icon: const Icon(Icons.graphic_eq_rounded),
            label: const Text('提取音轨（引擎待接入）'),
          ),
          const SizedBox(height: 8),
          Text(
            '当前阶段仅完成视频文件选择与基础信息展示，尚未执行音轨检测或格式转换。',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ProcessStep extends StatelessWidget {
  const _ProcessStep({
    required this.number,
    required this.title,
    required this.description,
    required this.state,
    this.active = false,
  });

  final String number;
  final String title;
  final String description;
  final String state;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outline;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.13),
            child: Text(number, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
          ),
          title: Text(title),
          subtitle: Text(description),
          trailing: Text(state, style: TextStyle(color: color, fontSize: 12)),
        ),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.icon,
    required this.title,
    required this.message,
    this.warning = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final color = warning ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Text(message, style: const TextStyle(height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
