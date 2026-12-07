import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CreatorWorkbenchPage extends StatefulWidget {
  const CreatorWorkbenchPage({super.key});
  @override
  State<CreatorWorkbenchPage> createState() => _CreatorWorkbenchPageState();
}

class _CreatorWorkbenchPageState extends State<CreatorWorkbenchPage> {
  static const _key = 'rongyin.creator.project.v1';
  static const _names = ['底鼓', '军鼓', '闭镲', '拍手'];
  static const _noteNames = ['C5', 'B4', 'A4', 'G4', 'F4', 'E4', 'D4', 'C4'];
  static const _frequencies = [523.25, 493.88, 440.0, 392.0, 349.23, 329.63, 293.66, 261.63];
  final AudioPlayer _player = AudioPlayer();
  late List<List<bool>> _beat;
  late List<List<bool>> _piano;
  List<double> _volumes = [.8, .5, .2, .3];
  double _bpm = 110, _pianoBpm = 110;
  bool _loaded = false, _rendering = false, _isPlaying = false;
  int _previewRunId = 0;
  String? _message, _error;

  @override
  void initState() {
    super.initState();
    _beat = List.generate(4, (_) => List.filled(16, false));
    _piano = List.generate(8, (_) => List.filled(8, false));
    _resetBeat(notify: false);
    _loadProject();
  }

  void _resetBeat({bool notify = true}) {
    _beat = List.generate(4, (_) => List.filled(16, false));
    _beat[0][0] = true;
    _beat[0][8] = true;
    _beat[1][4] = true;
    _beat[1][12] = true;
    for (var i = 0; i < 16; i += 2) { _beat[2][i] = true; }
    _beat[3][12] = true;
    if (notify && mounted) setState(() {});
  }

  Future<void> _loadProject() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        final beat = data['beat'] as List?;
        final piano = data['piano'] as List?;
        if (beat?.length == 4) {
          _beat = beat!.map((row) => (row as List).map((v) => v == true).toList()).toList();
        }
        if (piano?.length == 8) {
          _piano = piano!.map((row) => (row as List).map((v) => v == true).toList()).toList();
        }
        final volumes = (data['volumes'] as List?)?.map((v) => (v as num).toDouble()).toList();
        if (volumes?.length == 4) _volumes = volumes!;
        _bpm = (data['bpm'] as num?)?.toDouble() ?? 110;
        _pianoBpm = (data['pianoBpm'] as num?)?.toDouble() ?? _bpm;
      }
    } catch (error) {
      _error = '读取本地工程失败：$error';
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _saveProject() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode({
      'beat': _beat, 'piano': _piano, 'volumes': _volumes,
      'bpm': _bpm, 'pianoBpm': _pianoBpm,
    }));
    if (mounted) setState(() => _message = '工程已保存在本机。');
  }

  Future<void> _playSequence({required bool drums}) async {
    if (_rendering || _isPlaying) return;
    final runId = ++_previewRunId;
    setState(() {
      _rendering = true;
      _isPlaying = false;
      _error = null;
      _message = drums ? '正在生成鼓机试听……' : '正在生成旋律试听……';
    });
    try {
      // Release the previous source before creating a new temporary WAV.
      await _player.stop();
      if (!mounted || runId != _previewRunId) return;
      final bytes = _renderWav(drums: drums);
      final directory = await getTemporaryDirectory();
      final wav = File('${directory.path}/rongyin_preview_${DateTime.now().microsecondsSinceEpoch}.wav');
      await wav.writeAsBytes(bytes, flush: true);
      if (!mounted || runId != _previewRunId) return;
      await _player.setFilePath(wav.path);
      await _player.setVolume(1.0);
      await _player.seek(Duration.zero);
      if (!mounted || runId != _previewRunId) return;
      setState(() {
        _rendering = false;
        _isPlaying = true;
        _message = drums ? '鼓机试听播放中。' : '旋律试听播放中。';
      });
      // Do not wait for the entire track here: playback completion is handled
      // separately so stop/cancel can update the UI immediately.
      unawaited(_finishPreviewPlayback(runId));
    } catch (error) {
      if (mounted && runId == _previewRunId) {
        setState(() {
          _rendering = false;
          _isPlaying = false;
          _error = '试听失败：$error';
        });
      }
    }
  }

  Future<void> _finishPreviewPlayback(int runId) async {
    try {
      await _player.play();
      if (mounted && runId == _previewRunId) {
        setState(() {
          _isPlaying = false;
          _message = '试听播放完成。';
        });
      }
    } catch (error) {
      if (mounted && runId == _previewRunId) {
        setState(() {
          _isPlaying = false;
          _error = '试听播放失败：$error';
        });
      }
    }
  }

  Future<void> _stopPreview() async {
    // Invalidate any pending render/play completion before stopping the player.
    ++_previewRunId;
    try {
      await _player.stop();
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _rendering = false;
          _message = '试听已停止。';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = '停止试听失败：$error');
    }
  }

  Uint8List _renderWav({required bool drums}) {
    const sampleRate = 22050;
    final bpm = drums ? _bpm : _pianoBpm;
    final steps = drums ? 16 : 8;
    final stepSeconds = 60.0 / bpm / (drums ? 4 : 2);
    final sampleCount = (sampleRate * stepSeconds * steps * 2).round();
    final samples = Float64List(sampleCount);
    for (var step = 0; step < steps * 2; step++) {
      final patternStep = step % steps;
      final start = (step * stepSeconds * sampleRate).round();
      if (drums) {
        for (var row = 0; row < 4; row++) {
          if (!_beat[row][patternStep]) continue;
          final length = math.min((sampleRate * .22).round(), sampleCount - start);
          for (var i = 0; i < length; i++) {
            final t = i / sampleRate;
            double value;
            if (row == 0) {
              value = math.sin(2 * math.pi * (125 * math.exp(-t * 18) + 38) * t) * math.exp(-t * 20) * _volumes[row];
            } else {
              final noise = math.sin((i + 1) * 12.9898) * math.cos((i + 7) * 4.1414);
              final decay = math.exp(-t * (row == 2 ? 48 : 24));
              value = noise * decay * _volumes[row] * (row == 2 ? .48 : .72);
              if (row == 1 || row == 3) {
                value += math.sin(2 * math.pi * (row == 1 ? 185 : 900) * t) * decay * _volumes[row] * .18;
              }
            }
            samples[start + i] += value;
          }
        }
      } else {
        for (var row = 0; row < 8; row++) {
          if (!_piano[row][patternStep]) continue;
          final length = math.min((sampleRate * .32).round(), sampleCount - start);
          for (var i = 0; i < length; i++) {
            final t = i / sampleRate;
            final envelope = math.exp(-t * 5.8) * math.min(1.0, t * 75);
            samples[start + i] += math.sin(2 * math.pi * _frequencies[row] * t) * envelope * .42;
          }
        }
      }
    }
    final pcm = ByteData(sampleCount * 2);
    for (var i = 0; i < sampleCount; i++) {
      pcm.setInt16(i * 2, (samples[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
    }
    final header = ByteData(44);
    void ascii(int offset, String value) {
      for (var i = 0; i < value.length; i++) { header.setUint8(offset + i, value.codeUnitAt(i)); }
    }
    ascii(0, 'RIFF');
    header.setUint32(4, 36 + pcm.lengthInBytes, Endian.little);
    ascii(8, 'WAVE'); ascii(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    header.setUint32(40, pcm.lengthInBytes, Endian.little);
    return Uint8List.fromList([...header.buffer.asUint8List(), ...pcm.buffer.asUint8List()]);
  }

  @override
  void dispose() { ++_previewRunId; _player.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        const Text('创作工作台', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        const Text('把灵感变成节奏与旋律。工程数据保存在本机。'),
        const SizedBox(height: 14),
        if (!_loaded) const LinearProgressIndicator(),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('🥁 鼓机 · 16 步音序器', style: TextStyle(fontWeight: FontWeight.bold))),
            TextButton(onPressed: _resetBeat, child: const Text('恢复默认')),
            TextButton(onPressed: () => setState(() { _beat = List.generate(4, (_) => List.filled(16, false)); }), child: const Text('清空')),
          ]),
          for (var row = 0; row < 4; row++)
            Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [
              SizedBox(width: 42, child: Text(_names[row], style: const TextStyle(fontSize: 11))),
              Expanded(child: GridView.builder(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 16, crossAxisSpacing: 3, mainAxisSpacing: 3),
                itemCount: 16,
                itemBuilder: (context, col) => InkWell(
                  onTap: () => setState(() { _beat[row][col] = !_beat[row][col]; }),
                  child: Container(decoration: BoxDecoration(
                    color: _beat[row][col] ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4), border: Border.all(color: Theme.of(context).dividerColor),
                  )),
                ),
              )),
            ])),
          Row(children: [
            const Text('BPM'),
            Expanded(child: Slider(value: _bpm, min: 60, max: 180, divisions: 120, onChanged: (v) => setState(() => _bpm = v))),
            Text(_bpm.round().toString()),
          ]),
          const Text('音量混音器', style: TextStyle(fontWeight: FontWeight.bold)),
          for (var row = 0; row < 4; row++)
            Row(children: [
              SizedBox(width: 42, child: Text(_names[row], style: const TextStyle(fontSize: 11))),
              Expanded(child: Slider(value: _volumes[row], min: 0, max: 1, onChanged: (v) => setState(() { _volumes[row] = v; }))),
              SizedBox(width: 34, child: Text('${(_volumes[row] * 100).round()}%')),
            ]),
          Row(children: [
            Expanded(child: FilledButton.icon(
              onPressed: _rendering || _isPlaying ? null : () => _playSequence(drums: true),
              icon: const Icon(Icons.play_arrow),
              label: Text(_isPlaying ? '正在试听' : '试听鼓机'),
            )),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: (_isPlaying || _rendering) ? _stopPreview : null,
              icon: const Icon(Icons.stop),
              label: const Text('停止'),
            ),
          ]),
        ]))),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('🎹 Piano Roll', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          const Text('点击音符格子编排旋律，点击试听。'),
          for (var row = 0; row < 8; row++)
            Row(children: [
              SizedBox(width: 38, child: Text(_noteNames[row], style: const TextStyle(fontSize: 11))),
              Expanded(child: GridView.builder(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 8, crossAxisSpacing: 4, mainAxisSpacing: 4),
                itemCount: 8,
                itemBuilder: (context, col) => InkWell(
                  onTap: () => setState(() { _piano[row][col] = !_piano[row][col]; }),
                  child: Container(decoration: BoxDecoration(
                    color: _piano[row][col] ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4), border: Border.all(color: Theme.of(context).dividerColor),
                  )),
                ),
              )),
            ]),
          Row(children: [
            const Text('BPM'),
            Expanded(child: Slider(value: _pianoBpm, min: 60, max: 180, divisions: 120, onChanged: (v) => setState(() => _pianoBpm = v))),
            Text(_pianoBpm.round().toString()),
          ]),
          Row(children: [
            Expanded(child: FilledButton.icon(
              onPressed: _rendering || _isPlaying ? null : () => _playSequence(drums: false),
              icon: const Icon(Icons.play_arrow),
              label: Text(_isPlaying ? '正在试听' : '试听旋律'),
            )),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _isPlaying ? _stopPreview : null,
              icon: const Icon(Icons.stop),
              label: const Text('停止'),
            ),
          ]),
        ]))),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _saveProject, icon: const Icon(Icons.save_outlined), label: const Text('保存本地工程'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(onPressed: _loadProject, icon: const Icon(Icons.refresh), label: const Text('重新载入'))),
        ]),
        if (_message != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_message!)),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        if (_rendering) const LinearProgressIndicator(),
        if (_isPlaying) const LinearProgressIndicator(),
      ],
    );
  }
}
