import 'package:shared_preferences/shared_preferences.dart';

enum RongbaoVoiceGender { male, female }

class RongbaoVoiceProfile {
  const RongbaoVoiceProfile({
    required this.id,
    required this.name,
    required this.description,
    required this.gender,
    required this.style,
    required this.pitch,
  });

  final String id;
  final String name;
  final String description;
  final RongbaoVoiceGender gender;
  final String style;
  final double pitch;

  static const all = <RongbaoVoiceProfile>[
    RongbaoVoiceProfile(id: 'male_young', name: '青年音', description: '清爽、自然，适合日常交流', gender: RongbaoVoiceGender.male, style: '男声', pitch: 1.0),
    RongbaoVoiceProfile(id: 'male少年', name: '少年音', description: '明亮、有朝气，表达更轻快', gender: RongbaoVoiceGender.male, style: '男声', pitch: 1.05),
    RongbaoVoiceProfile(id: 'male_shota', name: '小正太音', description: '活泼、可爱，带一点稚气', gender: RongbaoVoiceGender.male, style: '男声', pitch: 1.1),
    RongbaoVoiceProfile(id: 'male_gentle', name: '温柔男声', description: '舒缓、亲切，语气更柔和', gender: RongbaoVoiceGender.male, style: '男声', pitch: 0.97),
    RongbaoVoiceProfile(id: 'female_loli', name: '萝莉音', description: '轻快、可爱，声音表现更灵动', gender: RongbaoVoiceGender.female, style: '女声', pitch: 1.12),
    RongbaoVoiceProfile(id: 'female_girl', name: '少女音', description: '清甜、活泼，适合轻松聊天', gender: RongbaoVoiceGender.female, style: '女声', pitch: 1.07),
    RongbaoVoiceProfile(id: 'female_mature', name: '御姐音', description: '成熟、干练，表达清晰', gender: RongbaoVoiceGender.female, style: '女声', pitch: 0.98),
    RongbaoVoiceProfile(id: 'female_gentle', name: '温柔女声', description: '柔和、亲切，语速从容', gender: RongbaoVoiceGender.female, style: '女声', pitch: 1.02),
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
    final saved = prefs.getString(_voiceKey);
    return RongbaoVoiceProfile.all.any((voice) => voice.id == saved)
        ? saved!
        : 'male_young';
  }

  Future<double> loadRate() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getDouble(_rateKey) ?? 1.0;
    return saved.isFinite ? saved.clamp(0.75, 1.25).toDouble() : 1.0;
  }

  Future<bool> loadAutoSpeak() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoSpeakKey) ?? false;
  }

  Future<void> saveVoiceId(String id) async {
    if (!RongbaoVoiceProfile.all.any((voice) => voice.id == id)) {
      throw ArgumentError.value(id, 'id', 'Unknown Rongbao voice profile');
    }
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(_voiceKey, id);
    if (!saved) throw StateError('设备未能保存绒宝音色设置。');
  }

  Future<void> saveRate(double rate) async {
    final normalizedRate = rate.isFinite
        ? rate.clamp(0.75, 1.25).toDouble()
        : 1.0;
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setDouble(_rateKey, normalizedRate);
    if (!saved) throw StateError('设备未能保存绒宝语速设置。');
  }

  Future<void> saveAutoSpeak(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setBool(_autoSpeakKey, enabled);
    if (!saved) throw StateError('设备未能保存自动朗读设置。');
  }
}
