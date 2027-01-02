import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:audio_session/audio_session.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../music/music_submission_page.dart';
import '../visual/rongyin_modal.dart';
import '../visual/visual_settings_controller.dart';

class CreatorWorkbenchPage extends StatefulWidget {
  const CreatorWorkbenchPage({this.settings, super.key});
  final VisualSettingsController? settings;
  @override
  State<CreatorWorkbenchPage> createState() => _CreatorWorkbenchPageState();
}

class _CreatorWorkbenchPageState extends State<CreatorWorkbenchPage> {
  Future<T?> _showWorkbenchDialog<T>({required WidgetBuilder builder}) {
    return showRongYinDialog<T>(
      context: context,
      builder: builder,
      maskEnabled: widget.settings?.maskEnabled ?? true,
      maskOpacity: widget.settings?.maskOpacity ?? 0.48,
    );
  }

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
  Timer? _saveTimer;
  Future<void> _saveQueue = Future<void>.value();
  final TextEditingController _ideaController = TextEditingController();
  final TextEditingController _lyricsController = TextEditingController();
  final TextEditingController _styleController = TextEditingController();
  String _workbenchTab = '灵感创作';
  String _selectedGenre = '流行';
  File? _previewFile;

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
    if (notify && mounted) { setState(() {}); _scheduleProjectSave(); }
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

  Map<String, dynamic> _localProjectSnapshot() => {
    'beat': _beat.map((row) => List<bool>.from(row)).toList(),
    'piano': _piano.map((row) => List<bool>.from(row)).toList(),
    'volumes': List<double>.from(_volumes),
    'bpm': _bpm,
    'pianoBpm': _pianoBpm,
  };

  void _scheduleProjectSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 450), () {
      _enqueueProjectSave(showMessage: false).catchError((Object _) {});
    });
  }

  Future<void> _enqueueProjectSave({required bool showMessage}) {
    final snapshot = _localProjectSnapshot();
    final operation = _saveQueue.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString(_key, jsonEncode(snapshot));
      if (!saved) throw StateError('系统未确认工程数据写入成功。');
      if (mounted && showMessage) {
        setState(() => _message = '工程已保存在本机应用数据中；该位置不会显示在文件管理器里。');
      }
    });
    _saveQueue = operation.catchError((Object error) {
      if (mounted) setState(() => _error = '保存本地工程失败：$error');
    });
    return operation;
  }

  Future<void> _saveProject() async {
    _saveTimer?.cancel();
    try {
      await _enqueueProjectSave(showMessage: true);
    } catch (_) {
      // The queued save already exposes the concrete error in the workbench.
    }
  }

  Map<String, dynamic> _projectJsonData() => {
    'format': 'rongyin-creator-project',
    'formatVersion': 1,
    'name': '绒音创作工程',
    'schemaVersion': 1,
    'createdAt': DateTime.now().millisecondsSinceEpoch,
    'updatedAt': DateTime.now().millisecondsSinceEpoch,
    'beat': _beat,
    'piano': _piano,
    'volumes': _volumes,
    'bpm': _bpm.round(),
    'pianoBpm': _pianoBpm.round(),
  };

  String? _validateProjectJson(Map<String, dynamic> data) {
    final beat = data['beat'] ?? data['pattern'];
    final piano = data['piano'];
    final volumes = data['volumes'];
    final bpm = data['bpm'];
    final pianoBpm = data['pianoBpm'];
    if (beat is! List || beat.length != 4 ||
        beat.any((row) => row is! List || row.length != 16 ||
            row.any((value) => value is! bool))) {
      return '鼓机数据必须是 4×16 布尔矩阵。';
    }
    if (piano is! List || piano.length != 8 ||
        piano.any((row) => row is! List || row.length != 8 ||
            row.any((value) => value is! bool))) {
      return 'Piano Roll 数据必须是 8×8 布尔矩阵。';
    }
    if (volumes is! List || volumes.length != 4 ||
        volumes.any((value) => value is! num || value < 0 || value > 1)) {
      return '四个音色的音量必须在 0–1 之间。';
    }
    if (bpm is! num || bpm < 60 || bpm > 180) {
      return '鼓机 BPM 必须在 60–180 之间。';
    }
    if (pianoBpm is! num || pianoBpm < 60 || pianoBpm > 180) {
      return 'Piano Roll BPM 必须在 60–180 之间。';
    }
    return null;
  }

  Future<void> _submitCurrentProject() async {
    if (!_loaded || _rendering || _isPlaying) return;
    _saveTimer?.cancel();
    await _enqueueProjectSave(showMessage: false);
    if (!mounted) return;
    try {
      final previewBytes = _renderSubmissionWav();
      await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => MusicSubmissionPage(
          initialProjectData: _projectJsonData(),
          initialAudioBytes: previewBytes,
          initialAudioName: 'rongyin-creator-preview.wav',
        ),
      ));
    } catch (error) {
      if (mounted) setState(() => _error = '生成投稿试听音频失败：$error');
    }
  }

  Uint8List _renderSubmissionWav() {
    final drumWav = _renderWav(drums: true);
    final pianoWav = _renderWav(drums: false);
    if (drumWav.length < 44 || pianoWav.length < 44) {
      throw StateError('试听音频数据不完整。');
    }
    final drumData = ByteData.sublistView(drumWav, 44);
    final pianoData = ByteData.sublistView(pianoWav, 44);
    final drumSamples = drumData.lengthInBytes ~/ 2;
    final pianoSamples = pianoData.lengthInBytes ~/ 2;
    final sampleCount = math.max(drumSamples, pianoSamples);
    final pcm = ByteData(sampleCount * 2);
    for (var i = 0; i < sampleCount; i++) {
      final drum = i < drumSamples ? drumData.getInt16(i * 2, Endian.little) / 32768.0 : 0.0;
      final piano = i < pianoSamples ? pianoData.getInt16(i * 2, Endian.little) / 32768.0 : 0.0;
      final mixed = ((drum * .68) + (piano * .68)).clamp(-1.0, 1.0);
      pcm.setInt16(i * 2, (mixed * 32767).round(), Endian.little);
    }
    final header = ByteData(44);
    void ascii(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        header.setUint8(offset + i, value.codeUnitAt(i));
      }
    }
    ascii(0, 'RIFF');
    header.setUint32(4, 36 + pcm.lengthInBytes, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, 22050, Endian.little);
    header.setUint32(28, 44100, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    header.setUint32(40, pcm.lengthInBytes, Endian.little);
    return Uint8List.fromList([
      ...header.buffer.asUint8List(),
      ...pcm.buffer.asUint8List(),
    ]);
  }

  Future<void> _exportProjectJson() async {
    try {
      final data = _projectJsonData();
      final bytes = Uint8List.fromList(
        utf8.encode(const JsonEncoder.withIndent('  ').convert(data)),
      );
      final path = await FilePicker.platform.saveFile(
        dialogTitle: '导出绒音创作工程',
        fileName: 'rongyin-creator-project.rongyin.json',
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: bytes,
      );
      if (!mounted) return;
      if (path == null || path.trim().isEmpty) {
        setState(() => _message = '已取消导出，未生成文件。');
      } else {
        setState(() => _message = '创作工程 JSON 已导出：$path');
      }
    } catch (error) {
      if (mounted) setState(() => _error = '导出工程失败：$error');
    }
  }

  Future<void> _importProjectJson() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      if (file.size > 1024 * 1024) {
        throw const FormatException('工程文件超过 1 MiB，已拒绝导入。');
      }
      final bytes = file.bytes ??
          (file.path == null ? null : await File(file.path!).readAsBytes());
      if (bytes == null) {
        throw const FormatException('无法读取所选工程文件。');
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('文件内容不是有效的工程对象。');
      }
      final format = decoded['format'];
      if (format != null && format != 'rongyin-creator-project') {
        throw const FormatException('这不是绒音创作工程文件。');
      }
      final validationError = _validateProjectJson(decoded);
      if (validationError != null) throw FormatException(validationError);

      if (!mounted) return;
      final confirmed = await _showWorkbenchDialog<bool>(
        builder: (dialogContext) => AlertDialog(
          title: const Text('导入创作工程'),
          content: const Text('Android 当前版本使用单工程本地槽位。导入会替换当前本机创作工程，建议先导出备份。是否继续？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('继续导入'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      final beat = decoded['beat'] ?? decoded['pattern'] as List;
      setState(() {
        _beat = (beat as List)
            .map((row) => (row as List).cast<bool>().toList())
            .toList();
        _piano = (decoded['piano'] as List)
            .map((row) => (row as List).cast<bool>().toList())
            .toList();
        _volumes = (decoded['volumes'] as List)
            .map((value) => (value as num).toDouble())
            .toList();
        _bpm = (decoded['bpm'] as num).toDouble();
        _pianoBpm = (decoded['pianoBpm'] as num).toDouble();
      });
      await _saveProject();
      if (mounted) setState(() => _message = '工程导入成功，并已保存到本机。');
    } catch (error) {
      if (mounted) setState(() => _error = '导入工程失败：$error');
    }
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
      // Explicitly request a media playback session before rendering/playing.
      // This avoids relying on the platform's incidental default audio focus.
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      final sessionActive = await session.setActive(true);
      if (!sessionActive) {
        throw StateError('系统未能授予音频播放焦点，请检查媒体音量或其他正在播放的应用。');
      }
      // Release the previous source before creating a new temporary WAV.
      await _player.stop();
      if (!mounted || runId != _previewRunId) return;
      final bytes = _renderWav(drums: drums);
      final directory = await getTemporaryDirectory();
      final wav = File('${directory.path}/rongyin_preview_${DateTime.now().microsecondsSinceEpoch}.wav');
      await wav.writeAsBytes(bytes, flush: true);
      _previewFile = wav;
      if (!mounted || runId != _previewRunId) { await _releasePreviewResources(); return; }
      await _player.setAudioSource(
        AudioSource.file(
          wav.path,
          tag: MediaItem(
            id: wav.path,
            album: '绒音创作工作台',
            title: drums ? '鼓机试听' : '旋律试听',
          ),
        ),
      );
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
      await _releasePreviewResources();
      if (mounted && runId == _previewRunId) {
        setState(() {
          _rendering = false;
          _isPlaying = false;
          _error = '试听失败：$error';
        });
      }
    }
  }

  Future<void> _releasePreviewResources() async {
    try {
      final session = await AudioSession.instance;
      await session.setActive(false);
    } catch (_) {
      // Releasing audio focus is best-effort; playback state is already settled.
    }
    final file = _previewFile;
    _previewFile = null;
    if (file != null) {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {
        // Temporary-file cleanup must not interrupt the workbench UI.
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
    } finally {
      await _releasePreviewResources();
    }
  }

  Future<void> _stopPreview() async {
    // Invalidate any pending render/play completion before stopping the player.
    ++_previewRunId;
    try {
      await _player.stop();
      await _releasePreviewResources();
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
  void dispose() { _saveTimer?.cancel(); ++_previewRunId; unawaited(_releasePreviewResources()); _ideaController.dispose(); _lyricsController.dispose(); _styleController.dispose(); _player.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 1100;
      final contentWidth = wide ? 1420.0 : 900.0;
      return SafeArea(
        top: true,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: contentWidth),
            child: ListView(
              padding: EdgeInsets.fromLTRB(wide ? 28 : 16, 12, wide ? 28 : 16, 36),
              children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                '绒音创作空间',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: 25,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '从一个灵感开始，逐步完成你的作品。',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 15,
                  height: 1.45,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ])),
            if (wide) Icon(Icons.graphic_eq_rounded, size: 34, color: Theme.of(context).colorScheme.primary),
          ],
        ),
        const SizedBox(height: 15),
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF253D68), Color(0xFF55436F), Color(0xFF292B49)]),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.auto_awesome_rounded, color: Color(0xFFDCE7FF)),
              SizedBox(width: 8),
              Text('RONGYIN CREATIVE STUDIO', style: TextStyle(color: Color(0xFFDCE7FF), fontSize: 11, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 13),
            const Text('让灵感，\n长成一首歌。', style: TextStyle(color: Colors.white, fontSize: 25, height: 1.25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            Text('写下想法，选择声音的方向，再慢慢打磨作品。', style: TextStyle(color: Colors.white.withValues(alpha: .78), fontSize: 12)),
          ]),
        ),
        const SizedBox(height: 15),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: '灵感创作', label: Text('灵感创作'), icon: Icon(Icons.auto_awesome_outlined)),
            ButtonSegment(value: '高级创作', label: Text('高级创作'), icon: Icon(Icons.tune_rounded)),
            ButtonSegment(value: '制作工具', label: Text('制作工具'), icon: Icon(Icons.graphic_eq_rounded)),
          ],
          selected: {_workbenchTab},
          onSelectionChanged: (value) => setState(() => _workbenchTab = value.first),
        ),
        if (_workbenchTab != '制作工具') ...[
          const SizedBox(height: 15),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('创作灵感', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text('描述你想创作的歌曲，可以是一段故事、一种情绪，或几个关键词。', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 12),
                TextField(
                  controller: _ideaController,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    hintText: '例如：一首关于深夜城市、离别与重新出发的歌……',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 9),
                const Text('音乐风格', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(spacing: 7, runSpacing: 7, children: [
                  for (final genre in ['流行', '摇滚', '民谣', '电子', '说唱', '古风', '氛围音乐', 'R&B'])
                    ChoiceChip(label: Text(genre), selected: _selectedGenre == genre, onSelected: (_) => setState(() => _selectedGenre = genre)),
                ]),
                if (_workbenchTab == '高级创作') ...[
                  const SizedBox(height: 15),
                  const Text('歌词编辑', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 7),
                  TextField(
                    controller: _lyricsController,
                    minLines: 5,
                    maxLines: 10,
                    maxLength: 3000,
                    decoration: const InputDecoration(
                      hintText: '在这里写下自己的歌词……',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text('声音与编曲描述', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 7),
                  TextField(
                    controller: _styleController,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 500,
                    decoration: const InputDecoration(
                      hintText: '例如：女声、温柔但有力量，钢琴开场，副歌加入鼓组与弦乐。',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                const SizedBox(height: 13),
                Row(children: [
                  const Icon(Icons.info_outline, size: 17),
                  const SizedBox(width: 7),
                  Expanded(child: Text('AI歌曲生成服务尚未接入；当前可先整理创作方向，再使用下方制作工具编排节奏与旋律。', style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant))),
                ]),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: null,
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('AI生成歌曲（服务接入后开放）'),
                  ),
                ),
                const SizedBox(height: 4),
                Center(child: TextButton.icon(
                  onPressed: () => setState(() => _workbenchTab = '制作工具'),
                  icon: const Icon(Icons.graphic_eq_rounded),
                  label: const Text('进入节奏与旋律制作'),
                )),
              ]),
            ),
          ),
        ],
        if (_workbenchTab == '制作工具') ...[
          const SizedBox(height: 10),
          const Text('节奏与旋律制作', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('使用鼓机与钢琴卷帘手动编排，工程会自动保存在本机应用数据中。', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
        if (_workbenchTab == '制作工具') ...[
        if (!_loaded) const LinearProgressIndicator(),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('🥁 鼓机 · 16 步音序器', style: TextStyle(fontWeight: FontWeight.bold))),
            TextButton(onPressed: _resetBeat, child: const Text('恢复默认')),
            TextButton(onPressed: () { setState(() { _beat = List.generate(4, (_) => List.filled(16, false)); }); _scheduleProjectSave(); }, child: const Text('清空')),
          ]),
          for (var row = 0; row < 4; row++)
            Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [
              SizedBox(width: 42, child: Text(_names[row], style: const TextStyle(fontSize: 11))),
              Expanded(child: GridView.builder(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 16, crossAxisSpacing: 3, mainAxisSpacing: 3),
                itemCount: 16,
                itemBuilder: (context, col) => InkWell(
                  onTap: () { setState(() { _beat[row][col] = !_beat[row][col]; }); _scheduleProjectSave(); },
                  child: Container(decoration: BoxDecoration(
                    color: _beat[row][col] ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4), border: Border.all(color: Theme.of(context).dividerColor),
                  )),
                ),
              )),
            ])),
          Row(children: [
            const Text('BPM'),
            Expanded(child: Slider(value: _bpm, min: 60, max: 180, divisions: 120, onChanged: (v) { setState(() => _bpm = v); _scheduleProjectSave(); })),
            Text(_bpm.round().toString()),
          ]),
          const Text('音量混音器', style: TextStyle(fontWeight: FontWeight.bold)),
          for (var row = 0; row < 4; row++)
            Row(children: [
              SizedBox(width: 42, child: Text(_names[row], style: const TextStyle(fontSize: 11))),
              Expanded(child: Slider(value: _volumes[row], min: 0, max: 1, onChanged: (v) { setState(() { _volumes[row] = v; }); _scheduleProjectSave(); })),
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
                  onTap: () { setState(() { _piano[row][col] = !_piano[row][col]; }); _scheduleProjectSave(); },
                  child: Container(decoration: BoxDecoration(
                    color: _piano[row][col] ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4), border: Border.all(color: Theme.of(context).dividerColor),
                  )),
                ),
              )),
            ]),
          Row(children: [
            const Text('BPM'),
            Expanded(child: Slider(value: _pianoBpm, min: 60, max: 180, divisions: 120, onChanged: (v) { setState(() => _pianoBpm = v); _scheduleProjectSave(); })),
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
          Expanded(child: OutlinedButton.icon(onPressed: _loaded ? _saveProject : null, icon: const Icon(Icons.save_outlined), label: const Text('保存本地工程'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(onPressed: _loaded ? _loadProject : null, icon: const Icon(Icons.refresh), label: const Text('重新载入'))),
        ]),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _loaded && !_rendering && !_isPlaying ? _submitCurrentProject : null,
          icon: const Icon(Icons.send_outlined),
          label: const Text('生成试听音频并加入投稿'),
        )),
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 8),
          child: Text('会把当前工程与鼓机、旋律混合生成的 WAV 试听音频一起附加到投稿草稿。'),
        ),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _loaded ? _importProjectJson : null, icon: const Icon(Icons.file_open_outlined), label: const Text('导入工程 JSON'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(onPressed: _loaded ? _exportProjectJson : null, icon: const Icon(Icons.ios_share), label: const Text('导出工程 JSON'))),
        ]),
        if (_message != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_message!)),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        if (_rendering) const LinearProgressIndicator(),
        if (_isPlaying) const LinearProgressIndicator(),
        ],
              ],
            ),
          ),
        ),
      );
    });
  }
}
