import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MotionOffset {
  const MotionOffset._();

  static Offset fromAcceleration(double x, double y) {
    final horizontal = (x / 9.8).clamp(-1.0, 1.0).toDouble();
    final vertical = (y / 9.8).clamp(-1.0, 1.0).toDouble();
    return Offset(-horizontal * 18, -vertical * 18);
  }
}

class VisualSettingsController extends ChangeNotifier {
  VisualSettingsController({
    Stream<AccelerometerEvent> Function()? sensorStreamFactory,
  }) : _sensorStreamFactory = sensorStreamFactory;

  static const _motionKey = 'visual.motion.enabled';
  static const _meteorKey = 'visual.meteor.enabled';
  static const _parallaxKey = 'visual.parallax.enabled';
  static const _reduceMotionKey = 'visual.reduce_motion';
  static const _themeKey = 'visual.theme';

  final Stream<AccelerometerEvent> Function()? _sensorStreamFactory;
  SharedPreferences? _preferences;
  final ValueNotifier<String> _themeModeNotifier = ValueNotifier('dark');
  StreamSubscription<AccelerometerEvent>? _sensorSubscription;
  Timer? _sensorTimeout;

  bool _loaded = false;
  bool _motionEnabled = false;
  bool _meteorEnabled = true;
  bool _parallaxEnabled = true;
  bool _reduceMotion = false;
  String _themeMode = 'dark';
  bool _hasSensorData = false;
  String _motionStatus = '重力感应尚未启用。';
  Offset _motionOffset = Offset.zero;

  bool get loaded => _loaded;
  bool get motionEnabled => _motionEnabled;
  bool get meteorEnabled => _meteorEnabled;
  bool get parallaxEnabled => _parallaxEnabled;
  bool get reduceMotion => _reduceMotion;
  String get themeMode => _themeMode;
  ValueListenable<String> get themeModeListenable => _themeModeNotifier;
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
      _themeMode = prefs.getString(_themeKey) == 'light' ? 'light' : 'dark';
      _themeModeNotifier.value = _themeMode;
      _loaded = true;
      if (_motionEnabled && !_reduceMotion) {
        _startSensor();
        if (!_motionEnabled) await _saveBool(_motionKey, false);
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

  Future<void> setMeteorEnabled(bool enabled) async {
    _meteorEnabled = enabled;
    await _saveBool(_meteorKey, enabled);
    notifyListeners();
  }

  Future<void> setParallaxEnabled(bool enabled) async {
    _parallaxEnabled = enabled;
    if (!enabled) _motionOffset = Offset.zero;
    await _saveBool(_parallaxKey, enabled);
    notifyListeners();
  }

  Future<void> setReduceMotion(bool enabled) async {
    _reduceMotion = enabled;
    if (enabled) {
      _motionOffset = Offset.zero;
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

  Future<void> setThemeMode(String mode) async {
    _themeMode = mode == 'light' ? 'light' : 'dark';
    _themeModeNotifier.value = _themeMode;
    try {
      final prefs = _preferences ?? await SharedPreferences.getInstance();
      _preferences = prefs;
      await prefs.setString(_themeKey, _themeMode);
    } catch (error) {
      _motionStatus = '主题设置保存失败：$error';
    }
    notifyListeners();
  }

  void _startSensor() {
    if (_sensorSubscription != null) return;
    _hasSensorData = false;
    _motionStatus = '正在连接设备传感器……';
    _sensorTimeout?.cancel();
    try {
      final stream = _sensorStreamFactory?.call() ??\n          accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval);
      _sensorSubscription = stream.listen(
        (event) {
          if (!_motionEnabled || _reduceMotion) return;
          _motionOffset = MotionOffset.fromAcceleration(event.x, event.y);
          _sensorTimeout?.cancel();
          if (!_hasSensorData) {
            _hasSensorData = true;
            _motionStatus = '重力感应已连接。';
          }
          notifyListeners();
        },
        onError: (Object error) {
          _motionStatus = '传感器连接失败：$error';
          _motionEnabled = false;
          _hasSensorData = false;
          _motionOffset = Offset.zero;
          _sensorTimeout?.cancel();
          _sensorSubscription = null;
          unawaited(_saveBool(_motionKey, false));
          notifyListeners();
        },
        onDone: () {
          _motionStatus = '传感器数据流已中断，请重新检测。';
          _motionEnabled = false;
          _hasSensorData = false;
          _motionOffset = Offset.zero;
          _sensorTimeout?.cancel();
          _sensorSubscription = null;
          unawaited(_saveBool(_motionKey, false));
          notifyListeners();
        },
        cancelOnError: true,
      );
      _sensorTimeout = Timer(const Duration(seconds: 5), () {
        if (!_hasSensorData && _motionEnabled && !_reduceMotion) {
          _motionStatus = '连接超时：尚未收到设备传感器数据。请重新检测；若持续失败，可能是系统未提供加速度传感器数据。';
          notifyListeners();
        }
      });
    } catch (error) {
      _motionStatus = '传感器启动失败：$error';
      _motionEnabled = false;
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
    _sensorSubscription?.cancel();
    _sensorSubscription = null;
    _sensorTimeout?.cancel();
    _sensorTimeout = null;
    _themeModeNotifier.dispose();
    super.dispose();
  }
}
