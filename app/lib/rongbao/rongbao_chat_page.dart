import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';

import '../easter_egg/official_easter_egg.dart';
import '../holiday_interaction/holiday_phrase_interaction.dart';
import 'rongbao_chat_service.dart';
import 'rongbao_memory_page.dart';
import 'rongbao_memory_service.dart';

class RongbaoChatPage extends StatefulWidget {
  const RongbaoChatPage({this.onOpenVoiceSettings, super.key});

  final VoidCallback? onOpenVoiceSettings;

  @override
  State<RongbaoChatPage> createState() => _RongbaoChatPageState();
}

class _RongbaoChatPageState extends State<RongbaoChatPage> {
  final _historyStore = RongbaoChatHistory();
  final _memoryStore = RongbaoMemoryStore();
  final _provider = RongbaoHttpProvider.fromEnvironment();
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  List<RongbaoMessage> _messages = [];
  bool _loading = true;
  bool _sending = false;
  static const int _maxAttachments = 10;
  final List<PlatformFile> _pendingAttachments = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _provider.close();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final history = await _historyStore.load();
    if (!mounted) return;
    setState(() {
      _messages = history;
      _loading = false;
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _pickAttachments() async {
    if (_sending) return;
    final remaining = _maxAttachments - _pendingAttachments.length;
    if (remaining <= 0) {
      _showAttachmentNotice('每条绒宝消息最多添加 10 个附件。');
      return;
    }
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        withData: true,
      );
      if (result == null || !mounted) return;
      final picked = result.files;
      final accepted = picked.take(remaining).toList();
      setState(() => _pendingAttachments.addAll(accepted));
      if (picked.length > remaining) {
        _showAttachmentNotice('本次只添加了剩余的 $remaining 个名额，已有附件没有被替换。');
      }
      if (_pendingAttachments.any((file) => file.bytes == null)) {
        _showAttachmentNotice('部分文件无法读取预览数据，请重新选择。');
      }
    } catch (error) {
      if (mounted) _showAttachmentNotice('选择附件失败：$error');
    }
  }

  void _removePendingAttachment(int index) {
    setState(() => _pendingAttachments.removeAt(index));
  }

  void _showAttachmentNotice(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _attachmentDraft() {
    if (_pendingAttachments.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('待发送附件', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              Text('${_pendingAttachments.length}/$_maxAttachments',
                  style: const TextStyle(fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _pendingAttachments.length; i++)
                _attachmentPreview(_pendingAttachments[i], i),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '本地预览已就绪；附件上传接口尚未接入，因此暂不能与文字一起提交给绒宝。',
            style: TextStyle(fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _attachmentPreview(PlatformFile file, int index) {
    final ext = file.extension?.toLowerCase() ?? '';
    final isImage = const {'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp'}
        .contains(ext);
    final bytes = file.bytes;
    final child = isImage && bytes != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(bytes, width: 76, height: 76, fit: BoxFit.cover),
          )
        : Container(
            width: 76,
            height: 76,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  const {'mp3', 'm4a', 'wav', 'aac', 'ogg', 'flac'}.contains(ext)
                      ? Icons.audio_file_outlined
                      : Icons.insert_drive_file_outlined,
                ),
                const SizedBox(height: 4),
                Text(ext.isEmpty ? '文件' : ext.toUpperCase(),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10)),
              ],
            ),
          );
    return SizedBox(
      width: 84,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              child,
              Positioned(
                top: -7,
                right: -7,
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(width: 26, height: 26),
                  padding: EdgeInsets.zero,
                  onPressed: () => _removePendingAttachment(index),
                  icon: const Icon(Icons.cancel, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(file.name, maxLines: 2, overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10)),
          Text(_formatBytes(file.size), style: const TextStyle(fontSize: 9)),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _send() async {
    if (HolidayPhraseInteraction.tryConsumeChat(
      context,
      _inputController.text,
      clearInput: _inputController.clear,
    )) return;
    if (OfficialEasterEgg.tryConsume(
      context,
      _inputController.text,
      clearInput: _inputController.clear,
    )) return;
    final text = _inputController.text.trim();
    if (_sending) return;
    if (_pendingAttachments.isNotEmpty) {
      _showAttachmentNotice('附件预览已经完成，但上传服务尚未接入。为避免只发送文字而丢失附件，本次组合消息暂不提交。');
      return;
    }
    if (text.isEmpty) return;

    if (!_provider.isConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('绒宝的模型服务尚未接入，现在还不能发送消息。'),
        ),
      );
      return;
    }

    final userMessage = RongbaoMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      role: RongbaoMessageRole.user,
      content: text,
      createdAt: DateTime.now(),
    );

    setState(() {
      _messages = [..._messages, userMessage];
      _sending = true;
    });
    _inputController.clear();
    await _historyStore.save(_messages);
    _scrollToBottom();

    try {
      final memories = await _memoryStore.load();
      final reply = await _provider.generateReply(
        history: _messages,
        systemPrompt: RongbaoPersonality.systemPrompt +
            _memoryStore.buildPromptContext(memories),
      );
      if (!mounted) return;
      final assistantMessage = RongbaoMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        role: RongbaoMessageRole.assistant,
        content: reply,
        createdAt: DateTime.now(),
      );
      setState(() => _messages = [..._messages, assistantMessage]);
      await _historyStore.save(_messages);
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('绒宝暂时没有回应：$error')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空聊天记录？'),
        content: const Text('这会删除本机保存的绒宝聊天记录，无法撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _historyStore.clear();
    if (mounted) setState(() => _messages = []);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 8),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.auto_awesome, color: colors.onPrimaryContainer),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('绒宝', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                    Text('绒音智能助手', style: TextStyle(fontSize: 12)),
                  ],
                ),
              ),
              IconButton(
                tooltip: '管理长期记忆',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RongbaoMemoryPage(),
                    ),
                  );
                },
                icon: const Icon(Icons.psychology_outlined),
              ),
              IconButton(
                tooltip: '选择音色',
                onPressed: widget.onOpenVoiceSettings,
                icon: const Icon(Icons.record_voice_over_outlined),
              ),
              IconButton(
                tooltip: '清空聊天记录',
                onPressed: _messages.isEmpty ? null : _clearHistory,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
        _connectionBanner(colors),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _messages.isEmpty
                  ? _welcome(colors)
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                      itemCount: _messages.length + (_sending ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (_sending && index == _messages.length) {
                          return const _TypingIndicator();
                        }
                        return _MessageBubble(message: _messages[index]);
                      },
                    ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _attachmentDraft(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: '添加附件（最多 10 个）',
                      onPressed: _sending ? null : _pickAttachments,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.newline,
                        decoration: const InputDecoration(
                          hintText: '和绒宝说点什么……',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(22)),
                          ),
                          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: '发送',
                      onPressed: _provider.isConfigured && !_sending ? _send : null,
                      icon: const Icon(Icons.arrow_upward_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _connectionBanner(ColorScheme colors) {
    final configured = _provider.isConfigured;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            configured ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
            size: 18,
            color: configured ? colors.primary : colors.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              configured
                  ? '模型网关已配置 · 对话通过绒音服务端转发'
                  : '模型尚未连接 · 当前聊天界面与本地记录已就绪',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _welcome(ColorScheme colors) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.pets, size: 54, color: colors.primary),
            const SizedBox(height: 16),
            const Text(
              '你好，我是绒宝。',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              _provider.isConfigured
                  ? '今天想聊些什么？'
                  : '我的聊天界面已经准备好了，模型服务接入后，就能正式和你对话。',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant, height: 1.5),
            ),
            const SizedBox(height: 18),
            if (!_provider.isConfigured)
              const Text(
                '目前不会用模拟回复冒充真实 AI，也不会把 API Key 放在客户端。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final RongbaoMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == RongbaoMessageRole.user;
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: isUser ? colors.primaryContainer : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(17),
        ),
        child: SelectableText(
          message.content,
          style: TextStyle(
            color: isUser ? colors.onPrimaryContainer : colors.onSurface,
            height: 1.45,
          ),
        ),
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 9),
            Text('绒宝正在思考……'),
          ],
        ),
      ),
    );
  }
}
