import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/together_listening_state.dart';

void main() {
  TogetherPlaybackState snapshot({
    int revision = 1,
    bool isPlaying = true,
    int positionMs = 12000,
    int serverTimestampMs = 100000,
  }) =>
      TogetherPlaybackState(
        sessionId: 'session-1',
        participantIds: const ['user-a', 'user-b'],
        trackId: 'track-42',
        isPlaying: isPlaying,
        positionMs: positionMs,
        serverTimestampMs: serverTimestampMs,
        revision: revision,
      );

  test('requires exactly two distinct participants', () {
    expect(
      () => TogetherPlaybackState(
        sessionId: 'session-1',
        participantIds: const ['user-a'],
        trackId: null,
        isPlaying: false,
        positionMs: 0,
        serverTimestampMs: 0,
        revision: 0,
      ),
      throwsArgumentError,
    );
    expect(
      () => TogetherPlaybackState(
        sessionId: 'session-1',
        participantIds: const ['user-a', 'user-a'],
        trackId: null,
        isPlaying: false,
        positionMs: 0,
        serverTimestampMs: 0,
        revision: 0,
      ),
      throwsArgumentError,
    );
  });

  test('estimates playhead using server time only', () {
    expect(snapshot().positionAtServerTime(103500), 15500);
    expect(snapshot().positionAtServerTime(99000), 12000);
    expect(snapshot(isPlaying: false).positionAtServerTime(130000), 12000);
  });

  test('does not advance when there is no current track', () {
    final state = TogetherPlaybackState(
      sessionId: 'session-1',
      participantIds: const ['user-a', 'user-b'],
      trackId: null,
      isPlaying: true,
      positionMs: 0,
      serverTimestampMs: 100000,
      revision: 1,
    );
    expect(state.positionAtServerTime(150000), 0);
  });

  test('only a higher revision in the same session is newer', () {
    final first = snapshot(revision: 4);
    expect(snapshot(revision: 5).isNewerThan(first), isTrue);
    expect(snapshot(revision: 4).isNewerThan(first), isFalse);
    expect(snapshot(revision: 3).isNewerThan(first), isFalse);
    final otherSession = TogetherPlaybackState(
      sessionId: 'session-2',
      participantIds: const ['user-a', 'user-b'],
      trackId: 'track-42',
      isPlaying: true,
      positionMs: 12000,
      serverTimestampMs: 100000,
      revision: 99,
    );
    expect(otherSession.isNewerThan(first), isFalse);
  });

  test('round trips a playback snapshot through JSON', () {
    final original = snapshot(revision: 8);
    final decoded = TogetherPlaybackState.fromJson(original.toJson());
    expect(decoded.toJson(), original.toJson());
  });

  test('rejects malformed wire data', () {
    expect(
      () => TogetherPlaybackState.fromJson({
        'sessionId': 'session-1',
        'participantIds': ['user-a', 'user-b'],
        'trackId': 'track-42',
        'isPlaying': true,
        'positionMs': '12000',
        'serverTimestampMs': 100000,
        'revision': 1,
      }),
      throwsFormatException,
    );
  });
}
