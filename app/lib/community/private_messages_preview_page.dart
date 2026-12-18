import 'package:material_ui/material_ui.dart';

import 'rongyin_expression_picker.dart';
import '../easter_egg/official_easter_egg.dart';
import '../holiday_interaction/holiday_phrase_interaction.dart';
import '../visual/rongyin_modal.dart';
import '../visual/visual_settings_controller.dart';

/// 私信交互预览。所有消息只存在当前页面内存中，不会发送给其他用户。
class PrivateMessagesPreviewPage extends StatefulWidget {
  const PrivateMessagesPreviewPage({this.settings, super.key});

  final VisualSettingsController? settings;

  @override
  State<PrivateMessagesPreviewPage> createState() => _PrivateMessagesPreviewPageState();
}

class _PrivateMessagesPreviewPageState extends State<PrivateMessagesPreviewPage> {
  final List<_PreviewConversation> _conversations = [
    _PreviewConversation(
      name: '绒音小伙伴',
      subtitle: '示例会话 · 还没有真实联系人',
      messages: [
        _PreviewMessage('你好呀，欢迎来到绒音！', false),
        _PreviewMessage('这里是私信界面的交互预览。', false),
      ],
    ),
    _PreviewConversation(
      name: '音乐创作者',
      subtitle: '示例会话 · 本地演示',
      messages: [
        _PreviewMessage('今天有新的音乐灵感吗？', false),
      ],
    ),
  ];

  void _openConversation(_PreviewConversation conversation) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _PreviewChatPage(conversation: conversation, settings: widget.settings),
      ),
    );
  }

  void _openPrivacy() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const _PreviewPrivacyPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('绒音私信'),
        actions: [
          IconButton(
            tooltip: '隐私设置',
            onPressed: _openPrivacy,
            icon: const Icon(Icons.shield_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: const Color(0xFFF1EDFF),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: Color(0xFF7965A8)),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '界面预览模式：以下会话和消息均为示例内容。真实账号、好友关系和服务器消息服务尚未接入，发送内容不会到达其他用户。',
                    style: TextStyle(color: Color(0xFF5E5278), height: 1.35),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Row(
              children: [
                Text('最近消息', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const Spacer(),
                Text('示例数据', style: theme.textTheme.labelSmall),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: _conversations.length,
              separatorBuilder: (_, __) => const Divider(indent: 76, height: 1),
              itemBuilder: (context, index) {
                final conversation = _conversations[index];
                final last = conversation.messages.isEmpty
                    ? '还没有消息'
                    : conversation.messages.last.text;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  leading: const _FluffyAvatar(),
                  title: Text(conversation.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(last, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openConversation(conversation),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewConversation {
  _PreviewConversation({
    required this.name,
    required this.subtitle,
    required this.messages,
  });

  final String name;
  final String subtitle;
  final List<_PreviewMessage> messages;
}

class _PreviewMessage {
  _PreviewMessage(this.text, this.isMine);
  final String text;
  final bool isMine;
}

class _PreviewChatPage extends StatefulWidget {
  const _PreviewChatPage({required this.conversation, required this.settings});
  final _PreviewConversation conversation;
  final VisualSettingsController? settings;

  @override
  State<_PreviewChatPage> createState() => _PreviewChatPageState();
}

class _PreviewChatPageState extends State<_PreviewChatPage> {
  final TextEditingController _controller = TextEditingController();

  Future<T?> _showPreviewDialog<T>({required WidgetBuilder builder}) {
    return showRongYinDialog<T>(
      context: context,
      builder: builder,
      maskEnabled: widget.settings?.maskEnabled ?? true,
      maskOpacity: widget.settings?.maskOpacity ?? 0.48,
    );
  }

  void _send(String value) {
    if (HolidayPhraseInteraction.tryConsumeChat(
      context,
      value,
      clearInput: _controller.clear,
    )) return;
    if (OfficialEasterEgg.tryConsume(
      context,
      value,
      clearInput: _controller.clear,
    )) return;
    final text = value.trim();
    if (text.isEmpty) return;
    setState(() {
      widget.conversation.messages.add(_PreviewMessage(text, true));
      _controller.clear();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final conversation = widget.conversation;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(conversation.name),
            const Text('本地交互预览', style: TextStyle(fontSize: 11)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '会话信息',
            onPressed: () => _showPreviewDialog<void>(
              builder: (context) => AlertDialog(
                title: const Text('会话信息'),
                content: const Text('这是用于体验界面布局的示例会话，不对应真实用户。'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('知道了')),
                ],
              ),
            ),
            icon: const Icon(Icons.more_horiz),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: isDark ? const Color(0xFF302631) : const Color(0xFFFFF4F8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              '演示消息只在当前页面内存中显示，不会发送或保存到服务器。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? const Color(0xFFE8D7E2) : const Color(0xFF896477),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: conversation.messages.length,
              itemBuilder: (context, index) {
                final message = conversation.messages[index];
                return Align(
                  alignment: message.isMine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 280),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isDark
                          ? (message.isMine
                              ? const Color(0xFF503448)
                              : const Color(0xFF292632))
                          : (message.isMine
                              ? const Color(0xFFECE5FF)
                              : const Color(0xFFFFF0F5)),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      message.text,
                      style: TextStyle(
                        color: isDark
                            ? const Color(0xFFFFF1F6)
                            : const Color(0xFF302638),
                        height: 1.4,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Row(
                children: [
                  RongYinExpressionButton(settings: widget.settings, onSelected: _send),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      style: TextStyle(
                        color: isDark ? const Color(0xFFF5F0F7) : const Color(0xFF302638),
                      ),
                      decoration: InputDecoration(
                        hintText: '输入一条演示消息…',
                        hintStyle: TextStyle(
                          color: isDark ? const Color(0xFFB9AFBF) : const Color(0xFF82788C),
                        ),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF24212B) : const Color(0xFFF7F4FC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      onSubmitted: _send,
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: '添加到本地演示',
                    onPressed: () => _send(_controller.text),
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewPrivacyPage extends StatefulWidget {
  const _PreviewPrivacyPage();

  @override
  State<_PreviewPrivacyPage> createState() => _PreviewPrivacyPageState();
}

class _PreviewPrivacyPageState extends State<_PreviewPrivacyPage> {
  bool _allowStrangers = false;
  bool _showOnline = false;
  bool _messageRequests = true;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('私信与隐私')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          '以下开关仅用于预览设置布局，尚未连接账号或服务器。',
          style: TextStyle(color: Color(0xFF806D91)),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          value: _allowStrangers,
          onChanged: (value) => setState(() => _allowStrangers = value),
          title: const Text('允许陌生人直接私信'),
          subtitle: const Text('默认关闭，保护新用户免受陌生消息打扰'),
        ),
        SwitchListTile(
          value: _messageRequests,
          onChanged: (value) => setState(() => _messageRequests = value),
          title: const Text('启用消息请求箱'),
          subtitle: const Text('陌生人的消息先进入请求箱'),
        ),
        SwitchListTile(
          value: _showOnline,
          onChanged: (value) => setState(() => _showOnline = value),
          title: const Text('向他人显示在线状态'),
          subtitle: const Text('默认关闭，不展示精确位置'),
        ),
        const Divider(height: 28),
        ListTile(
          leading: const Icon(Icons.block_outlined),
          title: const Text('黑名单'),
          subtitle: const Text('屏蔽对象管理将在账号服务接入后开放'),
          onTap: () => _notice(context),
        ),
        ListTile(
          leading: const Icon(Icons.report_gmailerrorred_outlined),
          title: const Text('举报与安全'),
          subtitle: const Text('骚扰、冒充和不当内容举报入口'),
          onTap: () => _notice(context),
        ),
      ],
    ),
  );

  void _notice(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('该设置暂为界面预览，服务端功能尚未接入。')),
    );
  }
}

class _FluffyAvatar extends StatelessWidget {
  const _FluffyAvatar();

  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 48,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        colors: [Color(0xFFFFE8F0), Color(0xFFEAE2FF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: const Center(child: Text('ฅ', style: TextStyle(fontSize: 28, color: Color(0xFF8A719F)))),
  );
}
