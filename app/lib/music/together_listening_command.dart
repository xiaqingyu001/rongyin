/// A validated client command for the two-person listening control channel.
///
/// This is a wire-format model only. It does not send commands or imply that a
/// live server connection exists.
enum TogetherPlaybackAction { selectTrack, play, pause, seek }

class TogetherPlaybackCommand {
  TogetherPlaybackCommand({
    required this.requestId,
    required this.sessionId,
    required this.expectedRevision,
    required this.action,
    this.trackId,
    this.positionMs,
  }) {
    if (requestId.trim().isEmpty) {
      throw ArgumentError.value(requestId, 'requestId', 'must not be empty');
    }
    if (sessionId.trim().isEmpty) {
      throw ArgumentError.value(sessionId, 'sessionId', 'must not be empty');
    }
    if (expectedRevision < 0) {
      throw ArgumentError.value(
        expectedRevision,
        'expectedRevision',
        'must be non-negative',
      );
    }

    switch (action) {
      case TogetherPlaybackAction.selectTrack:
        if (trackId == null || trackId!.trim().isEmpty) {
          throw ArgumentError.value(
            trackId,
            'trackId',
            'is required for selectTrack',
          );
        }
        if (positionMs != null) {
          throw ArgumentError.value(
            positionMs,
            'positionMs',
            'is not used by selectTrack',
          );
        }
      case TogetherPlaybackAction.seek:
        if (positionMs == null || positionMs! < 0) {
          throw ArgumentError.value(
            positionMs,
            'positionMs',
            'must be non-negative for seek',
          );
        }
        if (trackId != null) {
          throw ArgumentError.value(
            trackId,
            'trackId',
            'is not used by seek',
          );
        }
      case TogetherPlaybackAction.play:
      case TogetherPlaybackAction.pause:
        if (trackId != null || positionMs != null) {
          throw ArgumentError(
            'play and pause commands do not accept trackId or positionMs',
          );
        }
    }
  }

  final String requestId;
  final String sessionId;
  final int expectedRevision;
  final TogetherPlaybackAction action;
  final String? trackId;
  final int? positionMs;

  String get actionName => switch (action) {
        TogetherPlaybackAction.selectTrack => 'selectTrack',
        TogetherPlaybackAction.play => 'play',
        TogetherPlaybackAction.pause => 'pause',
        TogetherPlaybackAction.seek => 'seek',
      };

  Map<String, Object?> toJson() {
    final payload = <String, Object?>{'action': actionName};
    if (trackId != null) payload['trackId'] = trackId;
    if (positionMs != null) payload['positionMs'] = positionMs;

    return {
      'type': 'playback.command',
      'requestId': requestId,
      'sessionId': sessionId,
      'expectedRevision': expectedRevision,
      'payload': payload,
    };
  }
}
