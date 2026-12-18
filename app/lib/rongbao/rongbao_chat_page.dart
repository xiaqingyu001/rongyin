import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'rongbao_ai_response.dart';
import 'rongbao_chat_service.dart';
import 'rongbao_conversation_controller.dart';
import 'rongbao_memory_page.dart';
import 'rongbao_memory_service.dart';
import 'rongbao_provider_settings.dart';
import 'rongbao_provider_settings_page.dart';
import 'rongbao_tts_service.dart';
import 'rongbao_voice_settings.dart';

class RongbaoChatPage extends StatefulWidget {
  const RongbaoChatPage({this.onOpenVoiceSettings, super.key});

  final VoidCallback? onOpenVoiceSettings;

  @override
  State<RongbaoChatPage> createState() => _RongbaoChatPageState();
}

class _RongbaoChatPageState extends State<RongbaoChatPage> {
  final _historyStore = RongbaoChatHistory();
  final _memoryStore = RongbaoMemoryStore();
  final _providerSettings = RongbaoProviderSettingsStore();
  final _voiceSettings = RongbaoVoiceSettings();
  final _conversation = RongbaoConversationController();
  late final RongbaoTtsService _ttsService;
  RongbaoModelProvider _provider = RongbaoHttpProvider.fromEnvironment();
  bool _usingUserProvider = false;
  bool _providerLoading = true;
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  List<RongbaoMessage> _messages = [];
  final Map<String, String> _voiceTextByMessageId = {};
  bool _loading = true;
  bool _sending = false;
  bool _speaking = false;
  int _speechUiGeneration = 0;
  RongbaoEmotion _currentEmotion = RongbaoEmotion.neutral;

  @override
  void initState() {
    super.initState();
    _ttsService = RongbaoTtsService();
    _loadHistory();
    _loadProvider();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _conversation.dispose();
    _closeProvider();
    unawaited(_ttsService.dispose());
    super.dispose();
  }

  void _closeProvider() {
    final provider = _provider;
    if (provider is RongbaoHttpProvider) provider.close();
    if (provider is RongbaoUserApiProvider) provider.close();
  }

  Future<void> _loadProvider() async {
    try {
      final config = await _providerSettings.loadConfig();
      if (config != null && await _providerSettings.hasApiKey()) {
        final apiKey = await _providerSettings.readApiKeyForRequest();
        final replacement = RongbaoUserApiProvider(
          config: config,
          apiKey: apiKey,
        );
        _closeProvider();
        _provider = replacement;
        _usingUserProvider = true;
      } else {
        _closeProvider();
        _provider = RongbaoHttpProvider.fromEnvironment();
        _usingUserProvider = false;
      }
    } catch (_) {
      _closeProvider();
      _provider = RongbaoHttpProvider.fromEnvironment();
      _usingUserProvider = false;
    } finally {
      if (mounted) setState(() => _providerLoading = false);
    }
  }

  Future<void> _openProviderSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const RongbaoProviderSettingsPage(),
      ),
    );
    if (!mounted) return;
    setState(() => _providerLoading = true);
    await _loadProvider();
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

  Future<void> _send() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _sending) return;

    if (_providerLoading || !_provider.isConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('绒宝的模型服务尚未接入，现在还不能发送消息。'),
        ),
      );
      return;
    }

    if (_speaking) await _stopSpeech();
    final generation = _conversation.beginThinking();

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
    _scrollToBottom();

    try {
      await _historyStore.save(_messages);
      if (!_conversation.isCurrentGeneration(generation)) return;
      final memories = await _memoryStore.load();
      if (!_conversation.isCurrentGeneration(generation)) return;
      final requestHistory = List<RongbaoMessage>.unmodifiable(_messages);
      final rawReply = await _provider.generateReply(
        history: requestHistory,
        systemPrompt: RongbaoPersonality.systemPrompt +
            _memoryStore.buildPromptContext(memories) +
            RongbaoAIResponse.systemPrompt,
      );
      if (!_conversation.isCurrentGeneration(generation)) return;
      final response = RongbaoAIResponse.parse(rawReply);
      if (!mounted) return;
      final assistantMessage = RongbaoMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        role: RongbaoMessageRole.assistant,
        content: response.reply,
        createdAt: DateTime.now(),
      );
      setState(() {
        _messages = [..._messages, assistantMessage];
        _voiceTextByMessageId[assistantMessage.id] = response.voiceText;
        _currentEmotion = response.emotion;
      });
      await _historyStore.save(_messages);
      _scrollToBottom();

      if (await _voiceSettings.loadAutoSpeak()) {
        unawaited(_speakTurnText(response.voiceText, generation));
      } else {
        _conversation.finishTurn(generation);
      }
    } catch (error) {
      if (!_conversation.isCurrentGeneration(generation)) return;
      _conversation.failTurn(generation, error);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('绒宝暂时没有回应：$error')),
      );
    } finally {
      if (mounted && _conversation.isCurrentGeneration(generation)) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _speakTurnText(String text, int generation) async {
    if (!_conversation.markSpeaking(generation)) return;
    await _speakText(text);
    _conversation.finishTurn(generation);
  }

  Future<void> _interruptCurrentTurn() async {
    if (!_conversation.canInterrupt) return;
    _conversation.interrupt();
    // Also invalidate any pending voice-preference read before it can start
    // playback after this stop request.
    await _stopSpeech();
    if (mounted) {
      setState(() => _sending = false);
    }
  }

  Future<void> _speakText(String text) async {
    if (_speaking || text.trim().isEmpty) return;
    final speechGeneration = ++_speechUiGeneration;
    setState(() => _speaking = true);
    try {
      final values = await Future.wait<Object>([
        _voiceSettings.loadVoiceId(),
        _voiceSettings.loadRate(),
      ]);
      if (speechGeneration != _speechUiGeneration) return;
      await _ttsService.speakSegments(
        segments: const RongbaoSpeechSegmenter().split(text),
        profile: RongbaoVoiceProfile.byId(values[0] as String),
        rate: values[1] as double,
      );
    } catch (error) {
      if (mounted && speechGeneration == _speechUiGeneration) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('语音播放失败：$error')),
        );
      }
    } finally {
      if (mounted && speechGeneration == _speechUiGeneration) {
        setState(() => _speaking = false);
      }
    }
  }

  Future<void> _stopSpeech() async {
    _speechUiGeneration++;
    await _ttsService.stop();
    if (mounted) setState(() => _speaking = false);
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
    if (mounted) {
      setState(() {
        _messages = [];
        _voiceTextByMessageId.clear();
      });
    }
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
                child: Icon(_emotionIcon(_currentEmotion), color: colors.onPrimaryContainer),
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
                tooltip: '模型接入设置',
                onPressed: _openProviderSettings,
                icon: const Icon(Icons.tune),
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
                tooltip: _conversation.isThinking
                    ? '打断当前回复'
                    : '停止语音',
                onPressed: _conversation.canInterrupt
                    ? _interruptCurrentTurn
                    : _speaking
                        ? _stopSpeech
                        : null,
                icon: Icon(
                  _conversation.isThinking
                      ? Icons.stop_circle_outlined
                      : Icons.volume_off_outlined,
                ),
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
        _conversationStatus(colors),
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
                        final message = _messages[index];
                        return _MessageBubble(
                          message: message,
                          onSpeak: message.role == RongbaoMessageRole.assistant
                              ? () => _speakText(_voiceTextByMessageId[message.id] ?? message.content)
                              : null,
                        );
                      },
                    ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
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
                  onPressed: !_providerLoading && _provider.isConfigured && !_sending ? _send : null,
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  IconData _emotionIcon(RongbaoEmotion emotion) {
    return switch (emotion) {
      RongbaoEmotion.happy => Icons.sentiment_very_satisfied,
      RongbaoEmotion.sad => Icons.sentiment_dissatisfied,
      RongbaoEmotion.angry => Icons.mood_bad,
      RongbaoEmotion.curious => Icons.psychology_alt_outlined,
      RongbaoEmotion.shy => Icons.sentiment_satisfied_alt,
      RongbaoEmotion.thinking => Icons.psychology_outlined,
      RongbaoEmotion.neutral => Icons.auto_awesome,
    };
  }

  Widget _conversationStatus(ColorScheme colors) {
    return AnimatedBuilder(
      animation: _conversation,
      builder: (context, _) {
        final phase = _conversation.phase;
        final label = switch (phase) {
          RongbaoConversationPhase.idle => '',
          RongbaoConversationPhase.thinking => '绒宝正在思考……可以随时打断',
          RongbaoConversationPhase.speaking => '绒宝正在朗读……',
          RongbaoConversationPhase.waitingForUser => '绒宝说完了，正在等你回应',
          RongbaoConversationPhase.interrupted => '这一轮已打断',
          RongbaoConversationPhase.error => '本轮回复遇到问题',
        };
        if (label.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 7, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        );
      },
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
              _providerLoading
                  ? '正在读取模型配置……'
                  : configured && _usingUserProvider
                      ? '已连接自定义模型 · 由你的设备直接请求服务商'
                      : configured
                          ? '模型网关已配置 · 对话通过绒音服务端转发'
                          : '模型尚未连接 · 可在设置中接入自己的 API',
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
                  : '我的聊天界面已经准备好了，可以在模型接入设置中配置自己的 API。',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant, height: 1.5),
            ),
            const SizedBox(height: 18),
            if (!_provider.isConfigured)
              const Text(
                '目前不会用模拟回复冒充真实 AI。自定义 API Key 会保存在设备安全存储中。',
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
  const _MessageBubble({required this.message, this.onSpeak});

  final RongbaoMessage message;
  final VoidCallback? onSpeak;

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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              message.content,
              style: TextStyle(
                color: isUser ? colors.onPrimaryContainer : colors.onSurface,
                height: 1.45,
              ),
            ),
            if (onSpeak != null)
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: '朗读这条回复',
                  visualDensity: VisualDensity.compact,
                  onPressed: onSpeak,
                  icon: const Icon(Icons.volume_up_outlined, size: 19),
                ),
              ),
          ],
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
