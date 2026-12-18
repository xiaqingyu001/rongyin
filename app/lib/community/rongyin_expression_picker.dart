// ignore_for_file: prefer_interpolation_to_compose_strings
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../visual/rongyin_modal.dart';
import '../visual/visual_settings_controller.dart';

/// 绒音原创字符表情、颜文字与本地自制文字贴纸选择器。
/// 图片贴纸、动图和跨设备同步需媒体存储与账号服务，后续独立接入。
class RongYinExpressionButton extends StatelessWidget {
  const RongYinExpressionButton({required this.onSelected, this.settings, this.tooltip = '绒表情', super.key});
  final ValueChanged<String> onSelected;
  final VisualSettingsController? settings;
  final String tooltip;

  static const emoji = <String>['🐾', '🐱', '🐰', '🧸', '🐼', '🐻', '🐣', '🦊', '🤍', '🩷', '💜', '🌷', '🫧', '🌙', '⭐', '🎀', '🥹', '🥺', '😽', '😴', '🍮', '🍓', '🍡', '🎵'];
  static const kaomoji = <String>['(ฅ´ω｀ฅ)', '(｡•̀ᴗ-)✧', '(๑•̀ㅂ•́)و✧', '(´｡• ᵕ •｡)', '૮₍ ˶ᵔ ᵕ ᵔ˶ ₎ა', '(つ≧▽≦)つ', 'ヾ(•ω•)o', '( •̀ ω •́ )✧', '（；´д｀）ゞ', 'இ௰இ', 'ฅ(＾・ω・＾ฅ)', 'ᓚᘏᗢ'];
  static const stickers = <String>['开心', '委屈', '抱抱', '疑惑', '困困', '加油', '喜欢', '听歌'];
  static const stickerCaptions = <String>['好耶！', '呜呜…', '给你抱抱', '诶？', '呼噜噜', '冲呀！', '喜欢你呀', '一起听歌'];

  Future<void> _open(BuildContext context) async {
    final value = await showRongYinBottomSheet<String>(
      context: context,
      maskEnabled: settings?.maskEnabled ?? true,
      maskOpacity: settings?.maskOpacity ?? 0.48,
      builder: (_) => _RongYinExpressionSheet(settings: settings),
    );
    if (value != null && value.isNotEmpty) onSelected(value);
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip, onPressed: () => _open(context),
    icon: const Icon(Icons.emoji_emotions_outlined),
  );
}

class _CreateTextStickerDialog extends StatefulWidget {
  const _CreateTextStickerDialog();

  @override
  State<_CreateTextStickerDialog> createState() => _CreateTextStickerDialogState();
}

class _CreateTextStickerDialogState extends State<_CreateTextStickerDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('制作文字表情'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 24,
        decoration: const InputDecoration(
          hintText: '写一句自己的表情文字',
          helperText: '例如：今天也要开心呀！',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('保存'),
        ),
      ],
    );
  }
}

class _ImageStickerEditResult {
  const _ImageStickerEditResult({
    required this.caption,
    required this.zoom,
    required this.addHearts,
  });

  final String caption;
  final double zoom;
  final bool addHearts;
}

class _EditImageStickerDialog extends StatefulWidget {
  const _EditImageStickerDialog({required this.imagePath});

  final String imagePath;

  @override
  State<_EditImageStickerDialog> createState() => _EditImageStickerDialogState();
}

class _EditImageStickerDialogState extends State<_EditImageStickerDialog> {
  final TextEditingController _captionController = TextEditingController();
  double _zoom = 1.0;
  bool _addHearts = true;

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.pop(
      context,
      _ImageStickerEditResult(
        caption: _captionController.text.trim(),
        zoom: _zoom,
        addHearts: _addHearts,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('制作绒音贴纸'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  SizedBox(
                    width: 240,
                    height: 240,
                    child: Transform.scale(
                      scale: _zoom,
                      child: Image.file(
                        File(widget.imagePath),
                        fit: BoxFit.cover,
                        width: 240,
                        height: 240,
                      ),
                    ),
                  ),
                  if (_captionController.text.trim().isNotEmpty)
                    Container(
                      margin: const EdgeInsets.all(10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xEFFFFFFF),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _captionController.text.trim(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF594A68),
                        ),
                      ),
                    ),
                  if (_addHearts)
                    const Positioned(
                      top: 8,
                      right: 10,
                      child: Text(
                        '♡ ✦',
                        style: TextStyle(
                          fontSize: 24,
                          color: Color(0xFFFFAFC8),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _captionController,
              maxLength: 16,
              decoration: const InputDecoration(
                labelText: '贴纸文字（可留空）',
                hintText: '例如：今天也要开心呀',
              ),
              onChanged: (_) => setState(() {}),
            ),
            Row(
              children: [
                const Text('画面缩放'),
                Expanded(
                  child: Slider(
                    value: _zoom,
                    min: 1,
                    max: 2.5,
                    onChanged: (value) => setState(() => _zoom = value),
                  ),
                ),
                Text(_zoom.toStringAsFixed(1) + '×'),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('添加爱心与星星装饰'),
              value: _addHearts,
              onChanged: (value) => setState(() => _addHearts = value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('生成贴纸'),
        ),
      ],
    );
  }
}

class _RongYinExpressionSheet extends StatefulWidget {
  const _RongYinExpressionSheet({this.settings});
  final VisualSettingsController? settings;
  @override
  State<_RongYinExpressionSheet> createState() => _RongYinExpressionSheetState();
}

class _RongYinExpressionSheetState extends State<_RongYinExpressionSheet> {
  Future<T?> _showStickerDialog<T>({required WidgetBuilder builder}) {
    return showRongYinDialog<T>(
      context: context,
      builder: builder,
      maskEnabled: widget.settings?.maskEnabled ?? true,
      maskOpacity: widget.settings?.maskOpacity ?? 0.48,
    );
  }

  static const _key = 'rongyin.expression.custom_text_stickers.v1';
  static const _imageKey = 'rongyin.expression.custom_image_stickers.v1';
  int _tab = 0;
  List<String> _custom = [];
  List<String> _images = [];
  bool _loaded = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() { _custom = prefs.getStringList(_key) ?? []; _images = prefs.getStringList(_imageKey) ?? []; _loaded = true; });
  }

  Future<void> _createTextSticker() async {
    final value = await _showStickerDialog<String>(
      builder: (_) => const _CreateTextStickerDialog(),
    );
    if (value == null || value.isEmpty || !mounted) return;
    final next = [..._custom, value];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, next);
    if (mounted) setState(() => _custom = next);
  }



  Future<void> _deleteTextSticker(int index) async {
    if (index < 0 || index >= _custom.length) return;
    final value = _custom[index];
    final confirmed = await _showStickerDialog<bool>(
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这条文字表情？'),
        content: Text('将从本机「我的创作」中删除：\n$value'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final next = [..._custom]..removeAt(index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, next);
    if (mounted) {
      setState(() => _custom = next);
      _showMessage('文字表情已删除。');
    }
  }

  Future<void> _importImageSticker() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.image, allowMultiple: false);
      if (result == null || result.files.isEmpty || !mounted) return;
      final picked = result.files.single;
      if (picked.path == null) { _showMessage('无法读取这张图片。'); return; }
      final source = File(picked.path!);
      if (!await source.exists()) { _showMessage('图片文件暂时无法访问。'); return; }
      if (await source.length() > 8 * 1024 * 1024) { _showMessage('图片不能超过 8 MB。'); return; }
      final extension = (picked.extension ?? '').toLowerCase();
      if (!['png', 'jpg', 'jpeg', 'webp'].contains(extension)) {
        _showMessage('目前支持 PNG、JPG 和 WebP。'); return;
      }
      final directory = await getApplicationDocumentsDirectory();
      final stickerDirectory = Directory(directory.path + '/rongyin_stickers');
      if (!await stickerDirectory.exists()) await stickerDirectory.create(recursive: true);
      final suffix = extension == 'jpeg' ? 'jpg' : extension;
      final destination = File(stickerDirectory.path + '/sticker_' +
          DateTime.now().microsecondsSinceEpoch.toString() + '.' + suffix);
      await source.copy(destination.path);
      final next = [..._images, destination.path];
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_imageKey, next);
      if (mounted) setState(() => _images = next);
    } catch (_) {
      _showMessage('导入失败，请检查文件权限后重试。');
    }
  }

  Future<void> _deleteImageSticker(String path) async {
    final confirmed = await _showStickerDialog<bool>(
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这张贴纸？'),
        content: const Text('只会删除保存在本机的贴纸副本。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('删除')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final next = [..._images]..remove(path);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_imageKey, next);
    try { final file = File(path); if (await file.exists()) await file.delete(); } catch (_) {}
    if (mounted) setState(() => _images = next);
  }

  void _showMessage(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _editImageSticker(String path) async {
    final edit = await _showStickerDialog<_ImageStickerEditResult>(
      builder: (_) => _EditImageStickerDialog(imagePath: path),
    );
    if (edit == null || !mounted) return;
    try {
      final editedPath = await _renderEditedSticker(
        path,
        edit.caption,
        edit.zoom,
        edit.addHearts,
      );
      final next = [..._images, editedPath];
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_imageKey, next);
      if (mounted) {
        setState(() => _images = next);
        _showMessage('新贴纸已保存到「图片贴纸」。');
      }
    } catch (_) {
      if (mounted) _showMessage('贴纸生成失败，请换一张图片再试。');
    }
  }

  Future<String> _renderEditedSticker(
    String sourcePath, String caption, double zoom, bool addHearts,
  ) async {
    final bytes = await File(sourcePath).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final source = frame.image;
    const outputSize = 512.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final bounds = const Rect.fromLTWH(0, 0, outputSize, outputSize);
    canvas.drawColor(const Color(0xFFFFF7FB), BlendMode.src);
    final side = source.width < source.height ? source.width.toDouble() : source.height.toDouble();
    final cropSide = side / zoom;
    final sourceRect = Rect.fromCenter(
      center: Offset(source.width / 2, source.height / 2),
      width: cropSide, height: cropSide,
    );
    final imageRect = bounds.deflate(12);
    final clip = RRect.fromRectAndRadius(imageRect, const Radius.circular(42));
    canvas.save();
    canvas.clipRRect(clip);
    canvas.drawImageRect(source, sourceRect, imageRect, Paint()..filterQuality = FilterQuality.high);
    canvas.restore();

    if (addHearts) {
      _drawStickerLabel(canvas, '♡  ✦  ♡', const Offset(34, 28), 34, const Color(0xFFFFAFC8));
    }
    if (caption.isNotEmpty) {
      final labelRect = const Rect.fromLTWH(32, 414, 448, 66);
      canvas.drawRRect(
        RRect.fromRectAndRadius(labelRect, const Radius.circular(30)),
        Paint()..color = const Color(0xEFFFFFFF),
      );
      final painter = TextPainter(
        text: TextSpan(text: caption, style: const TextStyle(
          color: Color(0xFF594A68), fontSize: 30, fontWeight: FontWeight.w700,
        )),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: 410);
      painter.paint(canvas, Offset((outputSize - painter.width) / 2, 430));
      painter.dispose();
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(512, 512);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) throw StateError('PNG encoding failed');
    final directory = await getApplicationDocumentsDirectory();
    final stickerDirectory = Directory(directory.path + '/rongyin_stickers');
    if (!await stickerDirectory.exists()) await stickerDirectory.create(recursive: true);
    final destination = File(stickerDirectory.path + '/edited_' +
      DateTime.now().microsecondsSinceEpoch.toString() + '.png');
    await destination.writeAsBytes(png.buffer.asUint8List(), flush: true);
    source.dispose();
    image.dispose();
    picture.dispose();
    codec.dispose();
    return destination.path;
  }

  void _drawStickerLabel(Canvas canvas, String value, Offset offset, double size, Color color) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: TextStyle(
        color: color, fontSize: size, fontWeight: FontWeight.w700,
      )),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
    painter.dispose();
  }

  void _previewImageSticker(String path) {
    _showStickerDialog<void>(
      builder: (dialogContext) => AlertDialog(
        title: const Text('我的图片贴纸'),
        content: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.file(File(path), fit: BoxFit.contain, height: 240),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('关闭')),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _editImageSticker(path);
            },
            child: const Text('编辑制作'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _deleteImageSticker(path);
            },
            child: const Text('删除这张'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context, '【本地图片贴纸】');
            },
            child: const Text('插入贴纸标记'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const tabs = ['绒音 Emoji', '颜文字', '文字贴纸', '我的创作', '图片贴纸'];
    final items = switch (_tab) {
      0 => RongYinExpressionButton.emoji,
      1 => RongYinExpressionButton.kaomoji,
      2 => RongYinExpressionButton.stickers,
      3 => _custom,
      _ => _images,
    };
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.52,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Text('绒表情', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('软乎乎的心情，装进每一次聊天。', style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (var i = 0; i < tabs.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(label: Text(tabs[i]), selected: _tab == i, onSelected: (_) => setState(() => _tab = i)),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: !_loaded
                ? const Center(child: CircularProgressIndicator())
                : _tab >= 3 && items.isEmpty
                  ? Center(child: Text(_tab == 4 ? '还没有图片贴纸，从手机导入一张喜欢的图片吧。' : '还没有自己的表情，点下方按钮制作第一张文字贴纸吧。'))
                  : GridView.builder(
                      itemCount: items.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.25),
                      itemBuilder: (context, index) => Material(
                        color: const [Color(0xFFFFF0F5), Color(0xFFF1EDFF), Color(0xFFEAF4FF), Color(0xFFFFF6E8)][index % 4],
                        borderRadius: BorderRadius.circular(20),
                        shadowColor: const Color(0x337C69B5),
                        elevation: 1,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () { if (_tab == 4) { _previewImageSticker(items[index]); } else { Navigator.pop(context, items[index]); } },
                          onLongPress: _tab == 3 ? () => _deleteTextSticker(index) : null,
                          child: Center(child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: _tab == 4
                              ? Image.file(File(items[index]), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined))
                              : _tab == 2
                              ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Expanded(child: _FluffyMascot(mood: index, size: 62)),
                                  Text(RongYinExpressionButton.stickerCaptions[index], style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                ])
                              : FittedBox(fit: BoxFit.scaleDown, child: Text(items[index], textAlign: TextAlign.center, style: TextStyle(fontSize: _tab == 0 ? 27 : 17))),
                          )),
                        ),
                      ),
                    ),
            ),
            if (_tab == 3) ...[
              if (_custom.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('轻点插入；长按即可删除自己制作的文字表情。', style: theme.textTheme.bodySmall),
                ),
              SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _createTextSticker, icon: const Icon(Icons.add), label: const Text('制作文字表情'))),
            ],
            if (_tab == 4) ...[
              SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _importImageSticker, icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('从手机导入图片贴纸'))),
              if (_images.isNotEmpty) Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('点击图片预览；在预览页可单独删除对应贴纸。', style: theme.textTheme.bodySmall),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}


/// 绒音原创「绒团」小吉祥物：以 Flutter 绘制，不依赖外部图片素材。
class _FluffyMascot extends StatelessWidget {
  const _FluffyMascot({required this.mood, this.size = 72});
  final int mood;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size, height: size,
    child: CustomPaint(painter: _FluffyMascotPainter(mood)),
  );
}

class _FluffyMascotPainter extends CustomPainter {
  const _FluffyMascotPainter(this.mood);
  final int mood;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    canvas.drawOval(const Rect.fromLTWH(15, 83, 70, 11), Paint()..color = const Color(0x1E8C75B5));

    final fur = Paint()..color = const Color(0xFFFFFEFC);
    final outline = Paint()
      ..color = const Color(0xFFE7DFF2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    final leftEar = Path()
      ..moveTo(23, 35)..quadraticBezierTo(12, 2, 39, 20)
      ..quadraticBezierTo(43, 28, 39, 39)..close();
    final rightEar = Path()
      ..moveTo(61, 39)..quadraticBezierTo(58, 8, 83, 18)
      ..quadraticBezierTo(91, 27, 76, 43)..close();
    canvas.drawPath(leftEar, fur);
    canvas.drawPath(leftEar, outline);
    canvas.drawPath(rightEar, fur);
    canvas.drawPath(rightEar, outline);
    canvas.drawOval(const Rect.fromLTWH(17, 23, 68, 67), fur);
    canvas.drawOval(const Rect.fromLTWH(17, 23, 68, 67), outline);

    final pink = Paint()..color = const Color(0xFFFFC7D7);
    canvas.drawOval(const Rect.fromLTWH(25, 61, 17, 9), pink);
    canvas.drawOval(const Rect.fromLTWH(61, 61, 17, 9), pink);

    final eye = Paint()
      ..color = const Color(0xFF51465D)
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (mood == 1 || mood == 4) {
      canvas.drawArc(const Rect.fromLTWH(31, 48, 13, 8), 0, 3.14, false, eye);
      canvas.drawArc(const Rect.fromLTWH(57, 48, 13, 8), 0, 3.14, false, eye);
    } else {
      canvas.drawCircle(const Offset(38, 52), 3.1, Paint()..color = const Color(0xFF51465D));
      canvas.drawCircle(const Offset(63, 52), 3.1, Paint()..color = const Color(0xFF51465D));
    }

    final mouth = Paint()
      ..color = const Color(0xFF806A88)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    if (mood == 3) {
      canvas.drawCircle(const Offset(50, 63), 3.5, Paint()..color = const Color(0xFFB98BAA));
    } else {
      final smile = Path()
        ..moveTo(45, 63)..quadraticBezierTo(50, mood == 1 ? 69 : 72, 56, 63);
      canvas.drawPath(smile, mouth);
    }

    if (mood == 6) {
      final heart = Path()
        ..moveTo(50, 17)..cubicTo(38, 7, 31, 22, 50, 34)
        ..cubicTo(69, 22, 62, 7, 50, 17)..close();
      canvas.drawPath(heart, Paint()..color = const Color(0xFFFFAFC8));
    } else {
      canvas.drawCircle(const Offset(50, 14), 3, Paint()..color = const Color(0xFFD8C8F5));
      canvas.drawCircle(const Offset(57, 18), 1.8, Paint()..color = const Color(0xFFFFC7D7));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FluffyMascotPainter oldDelegate) => oldDelegate.mood != mood;
}
