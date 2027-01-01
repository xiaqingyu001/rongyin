import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MotionOffset {
  const MotionOffset._();

  static Offset fromAcceleration(double x, double y) {
    final horizontal = (x / 9.8).clamp(-1.0, 1.0).toDouble();
    final vertical = (y / 9.8).clamp(-1.0, 1.0).toDouble();
    return Offset(-horizontal * 62, -vertical * 62);
  }
}

class VisualSettingsController extends ChangeNotifier with WidgetsBindingObserver {
  VisualSettingsController({
    Stream<AccelerometerEvent> Function()? sensorStreamFactory,
  }) : _sensorStreamFactory = sensorStreamFactory {
    WidgetsBinding.instance.addObserver(this);
    _themeTimer = Timer.periodic(const Duration(minutes: 1), (_) => _refreshScheduledTheme());
  }

  static const _motionKey = 'visual.motion.enabled';
  static const _meteorKey = 'visual.meteor.enabled';
  static const _parallaxKey = 'visual.parallax.enabled';
  static const _reduceMotionKey = 'visual.reduce_motion';
  static const _themeKey = 'visual.theme';
  static const _dayStartKey = 'visual.theme.day_start';
  static const _nightStartKey = 'visual.theme.night_start';
  static const _maskKey = 'visual.mask.enabled';
  static const _primaryColorKey = 'visual.color.primary';
  static const _surfaceColorKey = 'visual.color.surface';
  static const _textColorKey = 'visual.color.text';
  static const _cardOpacityKey = 'visual.opacity.card';
  static const _navigationOpacityKey = 'visual.opacity.navigation';
  static const _playerOpacityKey = 'visual.opacity.player';
  static const _maskOpacityKey = 'visual.opacity.mask';

  final Stream<AccelerometerEvent> Function()? _sensorStreamFactory;
  SharedPreferences? _preferences;
  final ValueNotifier<String> _themeModeNotifier = ValueNotifier('dark');
  StreamSubscription<AccelerometerEvent>? _sensorSubscription;
  Timer? _sensorTimeout;
  Timer? _themeTimer;
  Timer? _motionFrameTimer;
  Offset _pendingMotionOffset = Offset.zero;
  final ValueNotifier<Offset> _motionOffsetNotifier = ValueNotifier(Offset.zero);

  bool _loaded = false;
  bool _motionEnabled = false;
  bool _meteorEnabled = true;
  bool _parallaxEnabled = true;
  bool _reduceMotion = false;
  bool _maskEnabled = true;
  String _themeMode = 'dark';
  String _themeSelection = 'dark';
  int _dayStartMinutes = 420;
  int _nightStartMinutes = 1140;
  int _primaryColorValue = 0xFF5946C8;
  int _surfaceColorValue = 0xFF000000;
  int _textColorValue = 0xFFF5F5F5;
  double _cardOpacity = 1.0;
  double _navigationOpacity = 1.0;
  double _playerOpacity = 1.0;
  double _maskOpacity = 0.48;
  bool _hasSensorData = false;
  String _motionStatus = '重力感应尚未启用。';
  Offset _motionOffset = Offset.zero;

  bool get loaded => _loaded;
  Color get primaryColor => Color(_primaryColorValue);
  // Day mode is intentionally pure white with a stable dark foreground.
  // User-customized surface/text colors remain available in dark mode only.
  Color get surfaceColor => _themeMode == 'light'
      ? const Color(0xFFFFFFFF)
      : Color(_surfaceColorValue);
  Color get textColor => _themeMode == 'light'
      ? const Color(0xFF171717)
      : Color(_textColorValue);
  double get cardOpacity => _cardOpacity;
  double get navigationOpacity => _navigationOpacity;
  double get playerOpacity => _playerOpacity;
  double get maskOpacity => _maskOpacity;
  bool get motionEnabled => _motionEnabled;
  bool get meteorEnabled => _meteorEnabled;
  bool get parallaxEnabled => _parallaxEnabled;
  bool get reduceMotion => _reduceMotion;
  String get themeMode => _themeMode;
  String get themeSelection => _themeSelection;
  int get dayStartMinutes => _dayStartMinutes;
  int get nightStartMinutes => _nightStartMinutes;
  ValueListenable<String> get themeModeListenable => _themeModeNotifier;
  ValueListenable<Offset> get motionOffsetListenable => _motionOffsetNotifier;
  bool get maskEnabled => _maskEnabled;
  bool get hasSensorData => _hasSensorData;
  String get motionStatus => _motionStatus;
  Offset get motionOffset =>
      _parallaxEnabled && !_reduceMotion ? _motionOffset : Offset.zero;

  Future<void> load() async {
    try {
      _preferences = await SharedPreferences.getInstance();
      final prefs = _preferences!;
      _motionEnabled = prefs.getBool(_motionKey) ?? false;
      _meteorEnabled = prefs.getBool(_meteorKey) ?? true;
      _parallaxEnabled = prefs.getBool(_parallaxKey) ?? true;
      _reduceMotion = prefs.getBool(_reduceMotionKey) ?? false;
      final savedTheme = prefs.getString(_themeKey) ?? 'dark';
      _themeSelection = const ['system', 'light', 'dark', 'schedule'].contains(savedTheme) ? savedTheme : 'dark';
      _dayStartMinutes = (prefs.getInt(_dayStartKey) ?? 420).clamp(0, 1439).toInt();
      _nightStartMinutes = (prefs.getInt(_nightStartKey) ?? 1140).clamp(0, 1439).toInt();
      _resolveThemeMode();
      _maskEnabled = prefs.getBool(_maskKey) ?? true;
      _primaryColorValue = prefs.getInt(_primaryColorKey) ?? 0xFF5946C8;
      _surfaceColorValue = prefs.getInt(_surfaceColorKey) ??
          (_themeMode == 'light' ? 0xFFFFFFFF : 0xFF000000);
      _textColorValue = prefs.getInt(_textColorKey) ??
          (_themeMode == 'light' ? 0xFF151515 : 0xFFF5F5F5);
      _cardOpacity = (prefs.getDouble(_cardOpacityKey) ?? 1.0).clamp(0.25, 1.0).toDouble();
      _navigationOpacity = (prefs.getDouble(_navigationOpacityKey) ?? 1.0).clamp(0.25, 1.0).toDouble();
      _playerOpacity = (prefs.getDouble(_playerOpacityKey) ?? 1.0).clamp(0.25, 1.0).toDouble();
      _maskOpacity = (prefs.getDouble(_maskOpacityKey) ?? 0.48).clamp(0.15, 0.85).toDouble();
      _themeModeNotifier.value = _themeMode;
      _loaded = true;
      if (_motionEnabled && !_reduceMotion) {
        _startSensor();
      } else if (_motionEnabled) {
        _motionStatus = '已记住开启设置；减少动态效果期间暂停传感器。';
      }
    } catch (error) {
      _loaded = true;
      _motionStatus = '设置读取失败：$error';
    }
    notifyListeners();
  }

  Future<void> retryMotionSensor() async {
    if (!_motionEnabled || _reduceMotion) return;
    await _stopSensor();
    _startSensor();
    notifyListeners();
  }

  Future<void> setMotionEnabled(bool enabled) async {
    _motionEnabled = enabled;
    _hasSensorData = false;
    _motionOffset = Offset.zero;
    if (enabled && !_reduceMotion) {
      _startSensor();
    } else {
      await _stopSensor();
      _motionStatus = enabled
          ? '已记住开启设置；减少动态效果期间暂停传感器。'
          : '重力感应已关闭，设置已保存。';
    }
    await _saveBool(_motionKey, _motionEnabled);
    notifyListeners();
  }

  Future<void> setMaskEnabled(bool enabled) async {
    _maskEnabled = enabled;
    await _saveBool(_maskKey, enabled);
    notifyListeners();
  }

  Future<void> setMeteorEnabled(bool enabled) async {
    _meteorEnabled = enabled;
    await _saveBool(_meteorKey, enabled);
    notifyListeners();
  }

  Future<void> setParallaxEnabled(bool enabled) async {
    _parallaxEnabled = enabled;
    if (!enabled) {
      _motionOffset = Offset.zero;
      _pendingMotionOffset = Offset.zero;
      _motionOffsetNotifier.value = Offset.zero;
    }
    await _saveBool(_parallaxKey, enabled);
    notifyListeners();
  }

  Future<void> setReduceMotion(bool enabled) async {
    _reduceMotion = enabled;
    if (enabled) {
      _motionOffset = Offset.zero;
      _motionOffsetNotifier.value = Offset.zero;
      await _stopSensor();
      if (_motionEnabled) {
        _motionStatus = '减少动态效果已开启，重力感应暂时暂停。';
      }
    } else if (_motionEnabled) {
      _startSensor();
    }
    await _saveBool(_motionKey, _motionEnabled);
    await _saveBool(_reduceMotionKey, enabled);
    notifyListeners();
  }

  Future<void> setCustomColor(String target, Color color) async {
    final value = color.toARGB32();
    final key = switch (target) {
      'primary' => _primaryColorKey,
      'surface' => _surfaceColorKey,
      'text' => _textColorKey,
      _ => null,
    };
    if (key == null) return;
    switch (target) {
      case 'primary':
        _primaryColorValue = value;
        break;
      case 'surface':
        _surfaceColorValue = value;
        break;
      case 'text':
        _textColorValue = value;
        break;
    }
    try {
      final prefs = _preferences ?? await SharedPreferences.getInstance();
      _preferences = prefs;
      await prefs.setInt(key, value);
    } catch (error) {
      _motionStatus = '颜色设置保存失败：$error';
    }
    notifyListeners();
  }

  Future<void> setOpacity(String target, double value) async {
    final bounded = (target == 'mask' ? value.clamp(0.15, 0.85) : value.clamp(0.25, 1.0)).toDouble();
    final key = switch (target) {
      'card' => _cardOpacityKey,
      'navigation' => _navigationOpacityKey,
      'player' => _playerOpacityKey,
      'mask' => _maskOpacityKey,
      _ => null,
    };
    if (key == null) return;
    switch (target) {
      case 'card':
        _cardOpacity = bounded;
        break;
      case 'navigation':
        _navigationOpacity = bounded;
        break;
      case 'player':
        _playerOpacity = bounded;
        break;
      case 'mask':
        _maskOpacity = bounded.clamp(0.15, 0.85).toDouble();
        break;
    }
    try {
      final prefs = _preferences ?? await SharedPreferences.getInstance();
      _preferences = prefs;
      await prefs.setDouble(key, target == 'mask' ? _maskOpacity : bounded);
    } catch (error) {
      _motionStatus = '透明度设置保存失败：$error';
    }
    notifyListeners();
  }

  Future<void> resetThemeCustomization() async {
    _primaryColorValue = 0xFF5946C8;
    _surfaceColorValue = _themeMode == 'light' ? 0xFFFFFFFF : 0xFF000000;
    _textColorValue = _themeMode == 'light' ? 0xFF151515 : 0xFFF5F5F5;
    _cardOpacity = 1.0;
    _navigationOpacity = 1.0;
    _playerOpacity = 1.0;
    _maskOpacity = 0.48;
    try {
      final prefs = _preferences ?? await SharedPreferences.getInstance();
      _preferences = prefs;
      await prefs.remove(_primaryColorKey);
      await prefs.remove(_surfaceColorKey);
      await prefs.remove(_textColorKey);
      await prefs.remove(_cardOpacityKey);
      await prefs.remove(_navigationOpacityKey);
      await prefs.remove(_playerOpacityKey);
      await prefs.remove(_maskOpacityKey);
    } catch (error) {
      _motionStatus = '恢复默认外观失败：$error';
    }
    notifyListeners();
  }

  Future<void> setThemeMode(String mode) async {
    if (!const ['system', 'light', 'dark', 'schedule'].contains(mode)) return;
    final wasLight = _themeMode == 'light';
    _themeSelection = mode;
    _resolveThemeMode();
    _applyDefaultSurfaceForBrightness(wasLight);
    _themeModeNotifier.value = _themeMode;
    try {
      final prefs = _preferences ?? await SharedPreferences.getInstance();
      _preferences = prefs;
      await prefs.setString(_themeKey, _themeSelection);
    } catch (error) {
      _motionStatus = '主题设置保存失败：$error';
    }
    notifyListeners();
  }

  Future<void> setScheduleTimes({int? dayStartMinutes, int? nightStartMinutes}) async {
    final wasLight = _themeMode == 'light';
    if (dayStartMinutes != null) _dayStartMinutes = dayStartMinutes.clamp(0, 1439).toInt();
    if (nightStartMinutes != null) _nightStartMinutes = nightStartMinutes.clamp(0, 1439).toInt();
    _resolveThemeMode();
    _applyDefaultSurfaceForBrightness(wasLight);
    _themeModeNotifier.value = _themeMode;
    try {
      final prefs = _preferences ?? await SharedPreferences.getInstance();
      _preferences = prefs;
      await prefs.setInt(_dayStartKey, _dayStartMinutes);
      await prefs.setInt(_nightStartKey, _nightStartMinutes);
    } catch (error) {
      _motionStatus = '昼夜时间保存失败：$error';
    }
    notifyListeners();
  }

  void _applyDefaultSurfaceForBrightness(bool wasLight) {
    final isLight = _themeMode == 'light';
    if (wasLight == isLight) return;
    if (_surfaceColorValue == (wasLight ? 0xFFFFFFFF : 0xFF000000)) {
      _surfaceColorValue = isLight ? 0xFFFFFFFF : 0xFF000000;
    }
    if (_textColorValue == (wasLight ? 0xFF151515 : 0xFFF5F5F5)) {
      _textColorValue = isLight ? 0xFF151515 : 0xFFF5F5F5;
    }
  }

  void _resolveThemeMode() {
    final now = DateTime.now();
    final minute = now.hour * 60 + now.minute;
    switch (_themeSelection) {
      case 'system':
        _themeMode = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.light ? 'light' : 'dark';
        break;
      case 'light':
        _themeMode = 'light';
        break;
      case 'schedule':
        final isNight = _nightStartMinutes >= _dayStartMinutes
            ? minute >= _nightStartMinutes || minute < _dayStartMinutes
            : minute >= _nightStartMinutes && minute < _dayStartMinutes;
        _themeMode = isNight ? 'dark' : 'light';
        break;
      default:
        _themeMode = 'dark';
    }
  }

  void _refreshScheduledTheme() {
    if (!_loaded || (_themeSelection != 'schedule' && _themeSelection != 'system')) return;
    final previous = _themeMode;
    _resolveThemeMode();
    if (previous == _themeMode) return;
    _applyDefaultSurfaceForBrightness(previous == 'light');
    _themeModeNotifier.value = _themeMode;
    notifyListeners();
  }

  @override
  void didChangePlatformBrightness() {
    if (_themeSelection == 'system') _refreshScheduledTheme();
  }

  void _startSensor() {
    if (_sensorSubscription != null) return;
    _hasSensorData = false;
    _motionStatus = '正在连接设备传感器……';
    _sensorTimeout?.cancel();
    try {
      final stream = _sensorStreamFactory?.call() ??
          accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval);
      _sensorSubscription = stream.listen(
        (event) {
          if (!_motionEnabled || _reduceMotion) return;
          _pendingMotionOffset = MotionOffset.fromAcceleration(event.x, event.y);
          _sensorTimeout?.cancel();
          if (!_hasSensorData) {
            _hasSensorData = true;
            _motionStatus = '重力感应已连接。';
            notifyListeners();
          }
        },
        onError: (Object error) {
          _motionStatus = '传感器连接失败：$error。开启设置已保留，可重新检测。';
          _hasSensorData = false;
          _motionOffset = Offset.zero;
          _pendingMotionOffset = Offset.zero;
          _motionOffsetNotifier.value = Offset.zero;
          _motionFrameTimer?.cancel();
          _motionFrameTimer = null;
          _sensorTimeout?.cancel();
          _sensorSubscription = null;
          notifyListeners();
        },
        onDone: () {
          _motionStatus = '传感器数据流已中断，开启设置已保留，请重新检测。';
          _hasSensorData = false;
          _motionOffset = Offset.zero;
          _pendingMotionOffset = Offset.zero;
          _motionOffsetNotifier.value = Offset.zero;
          _motionFrameTimer?.cancel();
          _motionFrameTimer = null;
          _sensorTimeout?.cancel();
          _sensorSubscription = null;
          notifyListeners();
        },
        cancelOnError: true,
      );
      _motionFrameTimer ??= Timer.periodic(const Duration(milliseconds: 33), (_) {
        if (!_motionEnabled || _reduceMotion || !_parallaxEnabled) return;
        final current = _motionOffset;
        final target = _pendingMotionOffset;
        final next = Offset(
          current.dx + (target.dx - current.dx) * 0.55,
          current.dy + (target.dy - current.dy) * 0.55,
        );
        if ((next - current).distance < 0.35) return;
        _motionOffset = next;
        _motionOffsetNotifier.value = next;
      });
      _sensorTimeout = Timer(const Duration(seconds: 5), () {
        if (!_hasSensorData && _motionEnabled && !_reduceMotion) {
          _motionStatus = '连接超时：尚未收到设备传感器数据。请重新检测；若持续失败，可能是系统未提供加速度传感器数据。';
          notifyListeners();
        }
      });
    } catch (error) {
      _motionStatus = '传感器启动失败：$error。开启设置已保留，可重新检测。';
      _hasSensorData = false;
      _motionOffset = Offset.zero;
    }
  }

  Future<void> _stopSensor() async {
    final subscription = _sensorSubscription;
    _sensorSubscription = null;
    _sensorTimeout?.cancel();
    _sensorTimeout = null;
    await subscription?.cancel();
    _hasSensorData = false;
    _motionOffset = Offset.zero;
    _pendingMotionOffset = Offset.zero;
    _motionOffsetNotifier.value = Offset.zero;
    _motionFrameTimer?.cancel();
    _motionFrameTimer = null;
  }

  Future<void> _saveBool(String key, bool value) async {
    try {
      final prefs = _preferences ?? await SharedPreferences.getInstance();
      _preferences = prefs;
      await prefs.setBool(key, value);
    } catch (error) {
      _motionStatus = '设置保存失败：$error';
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _themeTimer?.cancel();
    _themeTimer = null;
    _sensorSubscription?.cancel();
    _sensorSubscription = null;
    _sensorTimeout?.cancel();
    _sensorTimeout = null;
    _motionFrameTimer?.cancel();
    _motionFrameTimer = null;
    _motionOffsetNotifier.dispose();
    _themeModeNotifier.dispose();
    super.dispose();
  }
}
