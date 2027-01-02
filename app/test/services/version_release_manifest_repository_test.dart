import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rongyin_app/services/version_release_manifest.dart';
import 'package:rongyin_app/services/version_release_manifest_repository.dart';

void main() {
  final manifest = RongYinVersionReleaseManifest(
    platform: RongYinReleasePlatform.android,
    channel: RongYinReleaseChannel.beat,
    latestVersion: '1.26.1220',
    latestBuild: 115,
    minimumSupportedVersion: '1.26.1219',
    minimumSupportedBuild: 114,
    urgency: RongYinUpdateUrgency.recommended,
    releaseNotes: '测试更新',
    downloadUri: Uri.parse('https://downloads.example.invalid/rongyin.apk'),
  );

  RongYinVersionReleaseManifestRepository repository(
    http.Client client, {
    RongYinReleasePlatform platform = RongYinReleasePlatform.android,
    RongYinReleaseChannel channel = RongYinReleaseChannel.beat,
    int maxResponseBytes = 64 * 1024,
  }) {
    return RongYinVersionReleaseManifestRepository(
      endpoint: Uri.parse('https://updates.example.invalid/releases/android-beat.json'),
      platform: platform,
      channel: channel,
      client: client,
      maxResponseBytes: maxResponseBytes,
    );
  }

  test('fetches and decodes a matching platform release manifest', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/releases/android-beat.json');
      expect(request.headers['accept'], 'application/json');
      return http.Response(
        manifest.toJson().toString(),
        200,
      );
    });

    final jsonClient = MockClient((_) async => http.Response(
          '{"platform":"android","channel":"beat",'
          '"latestVersion":"1.26.1220","latestBuild":115,'
          '"minimumSupportedVersion":"1.26.1219",'
          '"minimumSupportedBuild":114,"urgency":"recommended",'
          '"releaseNotes":"测试更新",'
          '"downloadUrl":"https://downloads.example.invalid/rongyin.apk"}',
          200,
        ));
    final repo = repository(jsonClient);
    addTearDown(repo.close);

    final result = await repo.fetch();
    expect(result.latestVersion, '1.26.1220');
    expect(result.latestBuild, 115);
  });

  test('rejects a manifest for a different platform or channel', () async {
    final client = MockClient((_) async => http.Response(
          '{"platform":"android","channel":"beat",'
          '"latestVersion":"1.26.1220","latestBuild":115,'
          '"urgency":"normal","releaseNotes":""}',
          200,
        ));
    final repo = repository(
      client,
      platform: RongYinReleasePlatform.harmonyOS,
    );
    addTearDown(repo.close);

    expect(repo.fetch, throwsFormatException);
  });

  test('rejects non-success HTTP responses', () async {
    final client = MockClient((_) async => http.Response('unavailable', 503));
    final repo = repository(client);
    addTearDown(repo.close);

    expect(repo.fetch, throwsA(isA<Exception>()));
  });

  test('rejects responses over the configured size limit', () async {
    final client = MockClient((_) async => http.Response('x' * 100, 200));
    final repo = repository(client, maxResponseBytes: 20);
    addTearDown(repo.close);

    expect(repo.fetch, throwsFormatException);
  });

  test('rejects an insecure manifest endpoint', () {
    expect(
      () => RongYinVersionReleaseManifestRepository(
        endpoint: Uri.parse('http://updates.example.invalid/releases.json'),
        platform: RongYinReleasePlatform.android,
        channel: RongYinReleaseChannel.beat,
      ),
      throwsArgumentError,
    );
  });
}
