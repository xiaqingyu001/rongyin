/// Lifecycle model for a two-person listening session.
///
/// This is a domain model only. It does not create invitations, authenticate
/// users, or connect devices to a live server.
enum TogetherSessionStatus { waiting, active, ended, expired }

class TogetherListeningSession {
  TogetherListeningSession({
    required this.sessionId,
    required this.initiatorId,
    required this.inviteeId,
    required this.status,
    required this.createdAtMs,
    required this.expiresAtMs,
    this.acceptedAtMs,
    this.endedAtMs,
    this.expiredAtMs,
  }) {
    if (sessionId.trim().isEmpty) {
      throw ArgumentError.value(sessionId, 'sessionId', 'must not be empty');
    }
    if (initiatorId.trim().isEmpty || inviteeId.trim().isEmpty) {
      throw ArgumentError('Both participant IDs must not be empty.');
    }
    if (initiatorId == inviteeId) {
      throw ArgumentError('A session requires two distinct participants.');
    }
    if (createdAtMs < 0 || expiresAtMs <= createdAtMs) {
      throw ArgumentError('Session timestamps are invalid.');
    }

    switch (status) {
      case TogetherSessionStatus.waiting:
        if (acceptedAtMs != null || endedAtMs != null || expiredAtMs != null) {
          throw ArgumentError('A waiting session cannot have terminal timestamps.');
        }
      case TogetherSessionStatus.active:
        if (acceptedAtMs == null ||
            acceptedAtMs! < createdAtMs ||
            acceptedAtMs! >= expiresAtMs ||
            endedAtMs != null ||
            expiredAtMs != null) {
          throw ArgumentError('An active session requires a valid acceptance time.');
        }
      case TogetherSessionStatus.ended:
        if (endedAtMs == null ||
            endedAtMs! < createdAtMs ||
            (acceptedAtMs != null &&
                (acceptedAtMs! < createdAtMs ||
                    acceptedAtMs! >= expiresAtMs ||
                    endedAtMs! < acceptedAtMs!)) ||
            expiredAtMs != null) {
          throw ArgumentError('An ended session has invalid timestamps.');
        }
      case TogetherSessionStatus.expired:
        if (acceptedAtMs != null ||
            expiredAtMs == null ||
            expiredAtMs! < expiresAtMs ||
            endedAtMs != null) {
          throw ArgumentError('An expired invitation has invalid timestamps.');
        }
    }
  }

  final String sessionId;
  final String initiatorId;
  final String inviteeId;
  final TogetherSessionStatus status;
  final int createdAtMs;
  final int expiresAtMs;
  final int? acceptedAtMs;
  final int? endedAtMs;
  final int? expiredAtMs;

  List<String> get participantIds => [initiatorId, inviteeId];

  bool isMember(String userId) =>
      userId == initiatorId || userId == inviteeId;

  bool canAccept(String userId, int nowMs) =>
      userId == inviteeId &&
      status == TogetherSessionStatus.waiting &&
      nowMs >= createdAtMs &&
      nowMs < expiresAtMs;

  /// Accepts the invitation. Only the invited participant may accept it.
  TogetherListeningSession accept(String userId, int nowMs) {
    if (!canAccept(userId, nowMs)) {
      throw StateError('This user cannot accept the session invitation.');
    }
    return TogetherListeningSession(
      sessionId: sessionId,
      initiatorId: initiatorId,
      inviteeId: inviteeId,
      status: TogetherSessionStatus.active,
      createdAtMs: createdAtMs,
      expiresAtMs: expiresAtMs,
      acceptedAtMs: nowMs,
    );
  }

  /// Either participant may end a waiting or active session.
  TogetherListeningSession end(String userId, int nowMs) {
    if (!isMember(userId)) {
      throw StateError('Only a session participant may end the session.');
    }
    if (status != TogetherSessionStatus.waiting &&
        status != TogetherSessionStatus.active) {
      throw StateError('Only a waiting or active session can be ended.');
    }
    if (nowMs < createdAtMs ||
        (acceptedAtMs != null && nowMs < acceptedAtMs!)) {
      throw ArgumentError.value(nowMs, 'nowMs', 'must not precede the session state');
    }
    return TogetherListeningSession(
      sessionId: sessionId,
      initiatorId: initiatorId,
      inviteeId: inviteeId,
      status: TogetherSessionStatus.ended,
      createdAtMs: createdAtMs,
      expiresAtMs: expiresAtMs,
      acceptedAtMs: acceptedAtMs,
      endedAtMs: nowMs,
    );
  }

  /// Expires an unaccepted invitation once its deadline has passed.
  TogetherListeningSession expire(int nowMs) {
    if (status != TogetherSessionStatus.waiting || nowMs < expiresAtMs) {
      throw StateError('Only an overdue waiting invitation can expire.');
    }
    return TogetherListeningSession(
      sessionId: sessionId,
      initiatorId: initiatorId,
      inviteeId: inviteeId,
      status: TogetherSessionStatus.expired,
      createdAtMs: createdAtMs,
      expiresAtMs: expiresAtMs,
      expiredAtMs: nowMs,
    );
  }

  Map<String, Object?> toJson() => {
        'sessionId': sessionId,
        'initiatorId': initiatorId,
        'inviteeId': inviteeId,
        'status': status.name,
        'createdAtMs': createdAtMs,
        'expiresAtMs': expiresAtMs,
        'acceptedAtMs': acceptedAtMs,
        'endedAtMs': endedAtMs,
        'expiredAtMs': expiredAtMs,
      };

  factory TogetherListeningSession.fromJson(Map<String, dynamic> json) {
    final sessionId = json['sessionId'];
    final initiatorId = json['initiatorId'];
    final inviteeId = json['inviteeId'];
    final statusName = json['status'];
    final createdAtMs = json['createdAtMs'];
    final expiresAtMs = json['expiresAtMs'];
    final acceptedAtMs = json['acceptedAtMs'];
    final endedAtMs = json['endedAtMs'];
    final expiredAtMs = json['expiredAtMs'];

    if (sessionId is! String ||
        initiatorId is! String ||
        inviteeId is! String ||
        statusName is! String ||
        createdAtMs is! int ||
        expiresAtMs is! int ||
        (acceptedAtMs != null && acceptedAtMs is! int) ||
        (endedAtMs != null && endedAtMs is! int) ||
        (expiredAtMs != null && expiredAtMs is! int)) {
      throw const FormatException('Invalid together-listening session data.');
    }

    final status = TogetherSessionStatus.values.where(
      (value) => value.name == statusName,
    );
    if (status.isEmpty) {
      throw const FormatException('Unknown together-listening session status.');
    }

    try {
      return TogetherListeningSession(
        sessionId: sessionId,
        initiatorId: initiatorId,
        inviteeId: inviteeId,
        status: status.first,
        createdAtMs: createdAtMs,
        expiresAtMs: expiresAtMs,
        acceptedAtMs: acceptedAtMs as int?,
        endedAtMs: endedAtMs as int?,
        expiredAtMs: expiredAtMs as int?,
      );
    } on ArgumentError catch (error) {
      throw FormatException('Invalid together-listening session: $error');
    }
  }
}
