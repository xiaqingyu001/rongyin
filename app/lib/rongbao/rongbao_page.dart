import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'rongbao_chat_page.dart';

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

  static RongbaoVoiceProfile byId(String? id) => all.firstWhere(
        (voice) => voice.id == id,
        orElse: () => all.first,
      );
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

  Future<void> _selectVoice(RongbaoVoiceProfile voice) async {
    try {
      await _settings.saveVoiceId(voice.id);
      if (mounted) setState(() => _voiceId = voice.id);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存音色偏好失败：$error')),
        );
      }
    }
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
                    '语音系统目前暂未接入。这里暂时保留你的声线偏好，但试听和自动朗读尚不可用。',
                  ),
                ),
              ],
            ),
          ),
        ),
        _voiceGroup('男声', RongbaoVoiceGender.male),
        _voiceGroup('女声', RongbaoVoiceGender.female),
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
                  subtitle: const Text('语音功能开放后生效'),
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
