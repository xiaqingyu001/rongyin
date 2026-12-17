import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/together_listening_command.dart';

void main() {
  test('serializes a select-track command using the protocol envelope', () {
    final command = TogetherPlaybackCommand(
      requestId: 'request-1',
      sessionId: 'session-1',
      expectedRevision: 7,
      action: TogetherPlaybackAction.selectTrack,
      trackId: 'authorized-track-1',
    );

    expect(command.toJson(), {
      'type': 'playback.command',
      'requestId': 'request-1',
      'sessionId': 'session-1',
      'expectedRevision': 7,
      'payload': {
        'action': 'selectTrack',
        'trackId': 'authorized-track-1',
      },
    });
  });

  test('serializes seek position without accepting a local file path', () {
    final command = TogetherPlaybackCommand(
      requestId: 'request-2',
      sessionId: 'session-1',
      expectedRevision: 8,
      action: TogetherPlaybackAction.seek,
      positionMs: 25000,
    );

    expect(command.toJson()['payload'], {
      'action': 'seek',
      'positionMs': 25000,
    });
  });

  test('play and pause commands have no action-specific payload fields', () {
    for (final action in [
      TogetherPlaybackAction.play,
      TogetherPlaybackAction.pause,
    ]) {
      final command = TogetherPlaybackCommand(
        requestId: 'request-3',
        sessionId: 'session-1',
        expectedRevision: 9,
        action: action,
      );
      expect((command.toJson()['payload'] as Map)['action'],
          action == TogetherPlaybackAction.play ? 'play' : 'pause');
      expect((command.toJson()['payload'] as Map).length, 1);
    }
  });

  test('rejects invalid action payload combinations', () {
    expect(
      () => TogetherPlaybackCommand(
        requestId: 'request-1',
        sessionId: 'session-1',
        expectedRevision: 0,
        action: TogetherPlaybackAction.selectTrack,
      ),
      throwsArgumentError,
    );
    expect(
      () => TogetherPlaybackCommand(
        requestId: 'request-1',
        sessionId: 'session-1',
        expectedRevision: 0,
        action: TogetherPlaybackAction.seek,
        positionMs: -1,
      ),
      throwsArgumentError,
    );
    expect(
      () => TogetherPlaybackCommand(
        requestId: 'request-1',
        sessionId: 'session-1',
        expectedRevision: 0,
        action: TogetherPlaybackAction.pause,
        positionMs: 100,
      ),
      throwsArgumentError,
    );
    expect(
      () => TogetherPlaybackCommand(
        requestId: 'request-1',
        sessionId: 'session-1',
        expectedRevision: -1,
        action: TogetherPlaybackAction.play,
      ),
      throwsArgumentError,
    );
  });
}
