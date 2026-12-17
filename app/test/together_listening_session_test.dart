import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/together_listening_session.dart';

void main() {
  TogetherListeningSession waitingSession() => TogetherListeningSession(
        sessionId: 'session-1',
        initiatorId: 'user-a',
        inviteeId: 'user-b',
        status: TogetherSessionStatus.waiting,
        createdAtMs: 1000,
        expiresAtMs: 6000,
      );

  test('creates a waiting session with exactly two distinct members', () {
    final session = waitingSession();
    expect(session.status, TogetherSessionStatus.waiting);
    expect(session.participantIds, ['user-a', 'user-b']);
    expect(session.isMember('user-a'), isTrue);
    expect(session.isMember('user-c'), isFalse);
  });

  test('only the invitee can accept before the invitation expires', () {
    final session = waitingSession();
    expect(session.canAccept('user-b', 2000), isTrue);
    expect(session.canAccept('user-a', 2000), isFalse);
    expect(session.canAccept('user-c', 2000), isFalse);
    expect(session.canAccept('user-b', 6000), isFalse);
    expect(
      () => session.accept('user-a', 2000),
      throwsStateError,
    );
    expect(
      () => session.accept('user-c', 2000),
      throwsStateError,
    );
  });

  test('acceptance transitions the session to active', () {
    final active = waitingSession().accept('user-b', 2500);
    expect(active.status, TogetherSessionStatus.active);
    expect(active.acceptedAtMs, 2500);
    expect(active.canAccept('user-b', 3000), isFalse);
  });

  test('either participant can end an active session', () {
    final active = waitingSession().accept('user-b', 2500);
    final ended = active.end('user-a', 4000);
    expect(ended.status, TogetherSessionStatus.ended);
    expect(ended.endedAtMs, 4000);
    expect(ended.acceptedAtMs, 2500);
  });

  test('a non-member cannot end a session', () {
    expect(
      () => waitingSession().end('user-c', 2000),
      throwsStateError,
    );
  });

  test('an overdue waiting invitation can expire but cannot be accepted', () {
    final expired = waitingSession().expire(6000);
    expect(expired.status, TogetherSessionStatus.expired);
    expect(expired.expiredAtMs, 6000);
    expect(
      () => expired.accept('user-b', 6001),
      throwsStateError,
    );
  });

  test('does not allow invalid lifecycle transitions', () {
    final active = waitingSession().accept('user-b', 2500);
    expect(() => active.expire(7000), throwsStateError);
    expect(() => waitingSession().expire(5999), throwsStateError);
    final ended = active.end('user-b', 4000);
    expect(() => ended.end('user-a', 5000), throwsStateError);
  });

  test('round trips session lifecycle data through JSON', () {
    final original = waitingSession().accept('user-b', 2500).end('user-a', 4000);
    final decoded = TogetherListeningSession.fromJson(original.toJson());
    expect(decoded.toJson(), original.toJson());
  });

  test('rejects malformed session data', () {
    expect(
      () => TogetherListeningSession.fromJson({
        'sessionId': 'session-1',
        'initiatorId': 'user-a',
        'inviteeId': 'user-b',
        'status': 'unknown',
        'createdAtMs': 1000,
        'expiresAtMs': 6000,
      }),
      throwsFormatException,
    );
  });
}
