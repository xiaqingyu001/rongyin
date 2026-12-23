enum MusicRepeatMode { off, all, one }

/// Platform-neutral queue navigation shared by Flutter targets.
/// The platform audio backend remains responsible for decoding and output.
class MusicQueue {
  MusicQueue([Iterable<String> trackIds = const []]) {
    replace(trackIds);
  }

  final List<String> _trackIds = <String>[];
  String? _currentTrackId;
  MusicRepeatMode repeatMode = MusicRepeatMode.off;

  List<String> get trackIds => List<String>.unmodifiable(_trackIds);
  String? get currentTrackId => _currentTrackId;
  bool get isEmpty => _trackIds.isEmpty;

  void replace(Iterable<String> trackIds, {bool preserveCurrent = true}) {
    final previous = _currentTrackId;
    _trackIds
      ..clear()
      ..addAll(trackIds.where((id) => id.trim().isNotEmpty).toSet());
    if (_trackIds.isEmpty) {
      _currentTrackId = null;
    } else if (preserveCurrent && previous != null && _trackIds.contains(previous)) {
      _currentTrackId = previous;
    } else {
      _currentTrackId = _trackIds.first;
    }
  }

  bool select(String trackId) {
    if (!_trackIds.contains(trackId)) return false;
    _currentTrackId = trackId;
    return true;
  }

  bool remove(String trackId) {
    final index = _trackIds.indexOf(trackId);
    if (index < 0) return false;
    final wasCurrent = _currentTrackId == trackId;
    _trackIds.removeAt(index);
    if (_trackIds.isEmpty) {
      _currentTrackId = null;
    } else if (wasCurrent) {
      _currentTrackId = _trackIds[index < _trackIds.length ? index : _trackIds.length - 1];
    }
    return true;
  }

  String? next({bool trackCompleted = false}) {
    if (_currentTrackId == null || _trackIds.isEmpty) return null;
    if (repeatMode == MusicRepeatMode.one && trackCompleted) {
      return _currentTrackId;
    }
    final index = _trackIds.indexOf(_currentTrackId!);
    if (index < 0) return null;
    if (index + 1 < _trackIds.length) {
      _currentTrackId = _trackIds[index + 1];
      return _currentTrackId;
    }
    if (repeatMode == MusicRepeatMode.all) {
      _currentTrackId = _trackIds.first;
      return _currentTrackId;
    }
    return null;
  }

  String? previous() {
    if (_currentTrackId == null || _trackIds.isEmpty) return null;
    final index = _trackIds.indexOf(_currentTrackId!);
    if (index < 0) return null;
    if (index > 0) {
      _currentTrackId = _trackIds[index - 1];
      return _currentTrackId;
    }
    if (repeatMode == MusicRepeatMode.all) {
      _currentTrackId = _trackIds.last;
      return _currentTrackId;
    }
    return null;
  }

  void clear() {
    _trackIds.clear();
    _currentTrackId = null;
  }
}
