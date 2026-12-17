import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'rongbao_tts_service.dart';

enum RongbaoVoiceGender { male, female }

class RongbaoVoiceProfile {
  const RongbaoVoiceProfile({
    required this.id,
    required this.name,
    required this.description,
    required this.gender,
    required this.style,
  });

  final String id;
  final String name;
  final String description;
  final RongbaoVoiceGender gender;
  final String style;

  static const all = <RongbaoVoiceProfile>[
    RongbaoVoiceProfile(id: 'male_young', name: '青年音', description: '清爽、自然，适合日常交流', gender: RongbaoVoiceGender.male, style: '男声'),
    RongbaoVoiceProfile(id: 'male少年', name: '少年音', description: '明亮、有朝气，表达更轻快', gender: RongbaoVoiceGender.male, style: '男声'),
    RongbaoVoiceProfile(id: 'male_shota', name: '小正太音', description: '活泼、可爱，带一点稚气', gender: RongbaoVoiceGender.male, style: '男声'),
    RongbaoVoiceProfile(id: 'male_gentle', name: '温柔男声', description: '舒缓、亲切，语气更柔和', gender: RongbaoVoiceGender.male, style: '男声'),
    RongbaoVoiceProfile(id: 'female_loli', name: '萝莉音', description: '轻快、可爱，声音表现更灵动', gender: RongbaoVoiceGender.female, style: '女声'),
    RongbaoVoiceProfile(id: 'female_girl', name: '少女音', description: '清甜、活泼，适合轻松聊天', gender: RongbaoVoiceGender.female, style: '女声'),
    RongbaoVoiceProfile(id: 'female_mature', name: '御姐音', description: '成熟、干练，表达清晰', gender: RongbaoVoiceGender.female, style: '女声'),
    RongbaoVoiceProfile(id: 'female_gentle', name: '温柔女声', description: '柔和、亲切，语速从容', gender: RongbaoVoiceGender.female, style: '女声'),
  ];

  static RongbaoVoiceProfile byId(String? id) {
    return all.firstWhere(
      (voice) => voice.id == id,
      orElse: () => all.first,
    );
  }
}

class RongbaoVoiceSettings {
  static const _voiceKey = 'rongbao.voice.profile';
  static const _rateKey = 'rongbao.voice.rate';
  static const _autoSpeakKey = 'rongbao.voice.auto_speak';

  Future<String> loadVoiceId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_voiceKey) ?? 'male_young';
  }

  Future<double> loadRate() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_rateKey) ?? 1.0;
  }

  Future<bool> loadAutoSpeak() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoSpeakKey) ?? false;
  }

  Future<void> saveVoiceId(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_voiceKey, id);
  }

  Future<void> saveRate(double rate) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_rateKey, rate);
  }

  Future<void> saveAutoSpeak(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoSpeakKey, enabled);
  }
}

class RongbaoPage extends StatefulWidget {
  const RongbaoPage({super.key});

  @override
  State<RongbaoPage> createState() => _RongbaoPageState();
}

class _RongbaoPageState extends State<RongbaoPage> {
  final _settings = RongbaoVoiceSettings();
  final _ttsService = RongbaoTtsService();
  String _voiceId = 'male_young';
  double _rate = 1.0;
  bool _autoSpeak = false;
  bool _loading = true;
  bool _previewing = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final values = await Future.wait<Object>([
      _settings.loadVoiceId(),
      _settings.loadRate(),
      _settings.loadAutoSpeak(),
    ]);
    if (!mounted) return;
    setState(() {
      _voiceId = values[0] as String;
      _rate = values[1] as double;
      _autoSpeak = values[2] as bool;
      _loading = false;
    });
  }

  Future<void> _selectVoice(RongbaoVoiceProfile voice) async {
    setState(() => _voiceId = voice.id);
    await _settings.saveVoiceId(voice.id);
  }

  Future<void> _setRate(double value) async {
    setState(() => _rate = value);
    await _settings.saveRate(value);
  }

  Future<void> _setAutoSpeak(bool value) async {
    setState(() => _autoSpeak = value);
    await _settings.saveAutoSpeak(value);
  }

  Future<void> _previewVoice() async {
    if (_previewing) {
      await _ttsService.stop();
      if (mounted) setState(() => _previewing = false);
      return;
    }
    setState(() => _previewing = true);
    try {
      await _ttsService.speak(
        text: '诶！你来啦！我是绒宝！今天也要一起探索新东西吗？有什么想做的，尽管告诉我吧！',
        voiceId: _voiceId,
        rate: _rate,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('暂时无法试听：$error')),
        );
      }
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = RongbaoVoiceProfile.byId(_voiceId);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF263F70), Color(0xFF57446F)],
            ),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.auto_awesome, color: Colors.white, size: 22),
                SizedBox(width: 9),
                Text('绒宝', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800)),
              ]),
              SizedBox(height: 10),
              Text('你的智能伙伴，正在准备与您见面。',
                style: TextStyle(color: Colors.white, fontSize: 14)),
              SizedBox(height: 5),
              Text('AI 模型与声音系统相互独立：更换大脑，不必更换声音。',
                style: TextStyle(color: Color(0xFFD9E3FF), fontSize: 12)),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text('声音设置', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text('固定语音引擎架构，声线可以自由切换。', style: theme.textTheme.bodySmall),
        const SizedBox(height: 14),
        if (_loading)
          const Center(child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ))
        else ...[
          _voiceGroup(context, '男声', RongbaoVoiceGender.male),
          const SizedBox(height: 12),
          _voiceGroup(context, '女声', RongbaoVoiceGender.female),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('试听当前声线', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  const Text(
                    '使用设备本地语音引擎，不需要账号、云端 API 或网络。不同手机安装的语音包不同，实际音色会有差异；这里的声线预设主要调整音高与语速。',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _previewVoice,
                    icon: Icon(_previewing ? Icons.stop : Icons.play_arrow_rounded),
                    label: Text(_previewing ? '停止试听' : '试听「${selected.name}」'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.tune),
                    const SizedBox(width: 9),
                    const Expanded(child: Text('语音表现', style: TextStyle(fontWeight: FontWeight.w700))),
                    Text('${_rate.toStringAsFixed(1)}×'),
                  ]),
                  Slider(
                    value: _rate,
                    min: 0.75,
                    max: 1.25,
                    divisions: 10,
                    label: '${_rate.toStringAsFixed(1)}×',
                    onChanged: _setRate,
                  ),
                  const Text('语速偏好会保存到本机；具体音调和情绪控制将在语音引擎接入后开放。',
                    style: TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
          Card(
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              secondary: const Icon(Icons.record_voice_over_outlined),
              title: const Text('自动朗读回复'),
              subtitle: const Text('开启后，绒宝的文字回复将尝试自动播放语音'),
              value: _autoSpeak,
              onChanged: _setAutoSpeak,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline, size: 19),
              const SizedBox(width: 10),
              Expanded(child: Text(
                '当前已接入设备本地 TTS 试听。自动朗读还需要等绒宝对话模块接入后才能生效；登录页欢迎语也会在后续阶段启用。',
                style: theme.textTheme.bodySmall,
              )),
            ]),
          ),
        ],
      ],
    );
  }

  Widget _voiceGroup(BuildContext context, String title, RongbaoVoiceGender gender) {
    final voices = RongbaoVoiceProfile.all.where((voice) => voice.gender == gender);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            for (final voice in voices)
              RadioListTile<String>(
                value: voice.id,
                groupValue: _voiceId,
                onChanged: (_) => _selectVoice(voice),
                contentPadding: EdgeInsets.zero,
                title: Text(voice.name),
                subtitle: Text(voice.description),
                dense: true,
              ),
          ],
        ),
      ),
    );
  }
}
