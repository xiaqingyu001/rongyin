import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'rongbao_chat_page.dart';
import 'rongbao_voice_settings.dart';
import 'rongbao_tts_service.dart';

class RongbaoPage extends StatelessWidget {
  const RongbaoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return RongbaoChatPage(
      onOpenVoiceSettings: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const RongbaoVoiceSettingsPage(),
          ),
        );
      },
    );
  }
}

class RongbaoVoiceSettingsPage extends StatefulWidget {
  const RongbaoVoiceSettingsPage({super.key});

  @override
  State<RongbaoVoiceSettingsPage> createState() =>
      _RongbaoVoiceSettingsPageState();
}

class _RongbaoVoiceSettingsPageState
    extends State<RongbaoVoiceSettingsPage> {
  final _settings = RongbaoVoiceSettings();
  String _voiceId = 'male_young';
  double _rate = 1;
  bool _autoSpeak = false;
  bool _loading = true;
  bool _previewing = false;
  final _tts = RongbaoTtsService();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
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

  @override
  void dispose() {
    _tts.dispose();
    super.dispose();
  }

  Future<void> _previewVoice() async {
    if (_previewing) {
      await _tts.stop();
      if (mounted) setState(() => _previewing = false);
      return;
    }
    setState(() => _previewing = true);
    try {
      await _tts.speak(
        text: '你好，我是绒宝。很高兴认识你，今天也一起加油吧。',
        profile: RongbaoVoiceProfile.byId(_voiceId),
        rate: _rate,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('语音试听失败：$error')),
        );
      }
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  Future<void> _selectVoice(RongbaoVoiceProfile voice) async {
    setState(() => _voiceId = voice.id);
    await _settings.saveVoiceId(voice.id);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('绒宝音色')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('绒宝音色')),
      body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '使用设备当前安装的中文语音引擎进行朗读。不同手机提供的声音不同，音色名称是风格偏好，不保证能生成完全一致的真人声线。',
                  ),
                ),
              ],
            ),
          ),
        ),
        _voiceGroup('男声', RongbaoVoiceGender.male),
        _voiceGroup('女声', RongbaoVoiceGender.female),
        FilledButton.icon(
          onPressed: _previewVoice,
          icon: Icon(_previewing ? Icons.stop : Icons.play_arrow),
          label: Text(_previewing ? '停止试听' : '试听当前音色'),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('语速偏好：${_rate.toStringAsFixed(1)}×'),
                Slider(
                  value: _rate,
                  min: 0.75,
                  max: 1.25,
                  divisions: 10,
                  onChanged: (value) async {
                    setState(() => _rate = value);
                    await _settings.saveRate(value);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('自动朗读回复'),
                  subtitle: const Text('收到绒宝回复后自动使用设备语音引擎朗读'),
                  value: _autoSpeak,
                  onChanged: (value) async {
                    setState(() => _autoSpeak = value);
                    await _settings.saveAutoSpeak(value);
                  },
                ),
              ],
            ),
          ),
        ),
      ],
      ),
    );
  }

  Widget _voiceGroup(String title, RongbaoVoiceGender gender) {
    final voices = RongbaoVoiceProfile.all.where((voice) => voice.gender == gender);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            RadioGroup<String>(
              groupValue: _voiceId,
              onChanged: (value) {
                if (value != null) _selectVoice(RongbaoVoiceProfile.byId(value));
              },
              child: Column(
                children: [
                  for (final voice in voices)
                    RadioListTile<String>(
                      value: voice.id,
                      title: Text(voice.name),
                      subtitle: Text(voice.description),
                      dense: true,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
