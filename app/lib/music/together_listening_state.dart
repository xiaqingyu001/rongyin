/// Authoritative playback snapshot for a two-person listening session.
///
/// This is a transport/domain model only. It does not create a network session
/// or make local audio available to another device.
class TogetherPlaybackState {
  TogetherPlaybackState({
    required this.sessionId,
    required List<String> participantIds,
    required this.trackId,
    required this.isPlaying,
    required this.positionMs,
    required this.serverTimestampMs,
    required this.revision,
  }) : participantIds = List.unmodifiable(participantIds) {
    if (sessionId.trim().isEmpty) {
      throw ArgumentError.value(sessionId, 'sessionId', 'must not be empty');
    }
    if (this.participantIds.length != 2 ||
        this.participantIds.any((id) => id.trim().isEmpty) ||
        this.participantIds.toSet().length != 2) {
      throw ArgumentError.value(
        participantIds,
        'participantIds',
        'a session must contain exactly two distinct participants',
      );
    }
    if (positionMs < 0 || serverTimestampMs < 0 || revision < 0) {
      throw ArgumentError(
        'Playback position, timestamp and revision must be non-negative.',
      );
    }
    if (trackId != null && trackId!.trim().isEmpty) {
      throw ArgumentError.value(trackId, 'trackId', 'must be null or non-empty');
    }
  }

  final String sessionId;
  final List<String> participantIds;
  final String? trackId;
  final bool isPlaying;
  final int positionMs;
  final int serverTimestampMs;
  final int revision;

  /// Estimates the authoritative playhead at [serverNowMs].
  ///
  /// The caller must supply a server-clock estimate, not the device wall clock.
  int positionAtServerTime(int serverNowMs) {
    if (!isPlaying || trackId == null) return positionMs;
    final elapsed = serverNowMs - serverTimestampMs;
    return (positionMs + (elapsed < 0 ? 0 : elapsed))
        .clamp(0, 1 << 62)
        .toInt();
  }

  /// Older or duplicate snapshots must never overwrite a newer state.
  bool isNewerThan(TogetherPlaybackState other) =>
      sessionId == other.sessionId && revision > other.revision;

  Map<String, Object?> toJson() => {
        'sessionId': sessionId,
        'participantIds': participantIds,
        'trackId': trackId,
        'isPlaying': isPlaying,
        'positionMs': positionMs,
        'serverTimestampMs': serverTimestampMs,
        'revision': revision,
      };

  factory TogetherPlaybackState.fromJson(Map<String, dynamic> json) {
    final rawParticipants = json['participantIds'];
    if (rawParticipants is! List ||
        rawParticipants.any((value) => value is! String)) {
      throw const FormatException('participantIds must be a list of strings');
    }
    final sessionId = json['sessionId'];
    final trackId = json['trackId'];
    final isPlaying = json['isPlaying'];
    final positionMs = json['positionMs'];
    final serverTimestampMs = json['serverTimestampMs'];
    final revision = json['revision'];
    if (sessionId is! String ||
        (trackId != null && trackId is! String) ||
        isPlaying is! bool ||
        positionMs is! int ||
        serverTimestampMs is! int ||
        revision is! int) {
      throw const FormatException('Invalid together-listening playback snapshot');
    }
    try {
      return TogetherPlaybackState(
        sessionId: sessionId,
        participantIds: rawParticipants.cast<String>(),
        trackId: trackId as String?,
        isPlaying: isPlaying,
        positionMs: positionMs,
        serverTimestampMs: serverTimestampMs,
        revision: revision,
      );
    } on ArgumentError catch (error) {
      throw FormatException(
        'Invalid together-listening playback snapshot: $error',
      );
    }
  }
}
