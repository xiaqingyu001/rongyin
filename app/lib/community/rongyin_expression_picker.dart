import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 绒音原创字符表情、颜文字与本地自制文字贴纸选择器。
/// 图片贴纸、动图和跨设备同步需媒体存储与账号服务，后续独立接入。
class RongYinExpressionButton extends StatelessWidget {
  const RongYinExpressionButton({required this.onSelected, this.tooltip = '绒表情', super.key});
  final ValueChanged<String> onSelected;
  final String tooltip;

  static const emoji = <String>['🐾', '🐱', '🐰', '🧸', '🐼', '🐻', '🐣', '🦊', '🤍', '🩷', '💜', '🌷', '🫧', '🌙', '⭐', '🎀', '🥹', '🥺', '😽', '😴', '🍮', '🍓', '🍡', '🎵'];
  static const kaomoji = <String>['(ฅ´ω｀ฅ)', '(｡•̀ᴗ-)✧', '(๑•̀ㅂ•́)و✧', '(´｡• ᵕ •｡)', '૮₍ ˶ᵔ ᵕ ᵔ˶ ₎ა', '(つ≧▽≦)つ', 'ヾ(•ω•)o', '( •̀ ω •́ )✧', '（；´д｀）ゞ', 'இ௰இ', 'ฅ(＾・ω・＾ฅ)', 'ᓚᘏᗢ'];
  static const stickers = <String>['软乎乎抱抱 🧸', '今天也要开心呀 🌷', '给你小爱心 ♡', '收到啦 ฅ՞•ﻌ•՞ฅ', '蹭蹭你的好运 ✨', '正在充电中… 🫧', '晚安好梦 🌙', '一起听歌嘛 🎧'];

  Future<void> _open(BuildContext context) async {
    final value = await showModalBottomSheet<String>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (_) => const _RongYinExpressionSheet(),
    );
    if (value != null && value.isNotEmpty) onSelected(value);
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip, onPressed: () => _open(context),
    icon: const Icon(Icons.emoji_emotions_outlined),
  );
}

class _RongYinExpressionSheet extends StatefulWidget {
  const _RongYinExpressionSheet();
  @override
  State<_RongYinExpressionSheet> createState() => _RongYinExpressionSheetState();
}

class _RongYinExpressionSheetState extends State<_RongYinExpressionSheet> {
  static const _key = 'rongyin.expression.custom_text_stickers.v1';
  int _tab = 0;
  List<String> _custom = [];
  bool _loaded = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() { _custom = prefs.getStringList(_key) ?? []; _loaded = true; });
  }

  Future<void> _createTextSticker() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('制作文字表情'),
        content: TextField(
          controller: controller, autofocus: true, maxLength: 24,
          decoration: const InputDecoration(hintText: '写一句自己的表情文字', helperText: '例如：今天也要开心呀！'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('保存')),
        ],
      ),
    );
    controller.dispose();
    if (value == null || value.isEmpty || !mounted) return;
    final next = [..._custom, value];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, next);
    if (mounted) setState(() => _custom = next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const tabs = ['绒音 Emoji', '颜文字', '文字贴纸', '我的创作'];
    final items = switch (_tab) {
      0 => RongYinExpressionButton.emoji,
      1 => RongYinExpressionButton.kaomoji,
      2 => RongYinExpressionButton.stickers,
      _ => _custom,
    };
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.52,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
                : _tab == 3 && items.isEmpty
                  ? const Center(child: Text('还没有自己的表情，点下方按钮制作第一张文字贴纸吧。'))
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
                          onTap: () => Navigator.pop(context, items[index]),
                          child: Center(child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: FittedBox(fit: BoxFit.scaleDown, child: Text(items[index], textAlign: TextAlign.center, style: TextStyle(fontSize: _tab == 0 ? 27 : 17))),
                          )),
                        ),
                      ),
                    ),
            ),
            if (_tab == 3)
              SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _createTextSticker, icon: const Icon(Icons.add), label: const Text('制作文字表情'))),
          ]),
        ),
      ),
    );
  }
}
