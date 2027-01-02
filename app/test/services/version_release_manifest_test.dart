import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/services/version_release_manifest.dart';

void main() {
  group('RongYinVersionNumber', () {
    test('compares numeric components rather than text', () {
      expect(
        RongYinVersionNumber.parse('1.26.10')
            .compareTo(RongYinVersionNumber.parse('1.26.9')),
        greaterThan(0),
      );
      expect(
        RongYinVersionNumber.parse('1.26.1220')
            .compareTo(RongYinVersionNumber.parse('1.26.1220.0')),
        0,
      );
    });
  });

  group('RongYinVersionReleaseManifest', () {
    final manifest = RongYinVersionReleaseManifest(
      platform: RongYinReleasePlatform.android,
      channel: RongYinReleaseChannel.beat,
      latestVersion: '1.26.1221',
      latestBuild: 116,
      minimumSupportedVersion: '1.26.1219',
      minimumSupportedBuild: 110,
      urgency: RongYinUpdateUrgency.recommended,
      releaseNotes: '测试更新',
      downloadUri: Uri.parse('https://downloads.example.invalid/rongyin.apk'),
    );

    test('offers an update when the installed build is older', () {
      expect(
        manifest.assess(
          installedPlatform: RongYinReleasePlatform.android,
          installedChannel: RongYinReleaseChannel.beat,
          installedVersion: '1.26.1220',
          installedBuild: 115,
        ),
        RongYinUpdateDecision.updateAvailable,
      );
    });

    test('forces update below the declared compatibility floor', () {
      expect(
        manifest.assess(
          installedPlatform: RongYinReleasePlatform.android,
          installedChannel: RongYinReleaseChannel.beat,
          installedVersion: '1.26.1218',
          installedBuild: 109,
        ),
        RongYinUpdateDecision.forceUpdate,
      );
    });

    test('does not compare another platform or channel', () {
      expect(
        manifest.assess(
          installedPlatform: RongYinReleasePlatform.harmonyOS,
          installedChannel: RongYinReleaseChannel.beat,
          installedVersion: '1.26.1220',
          installedBuild: 115,
        ),
        RongYinUpdateDecision.channelMismatch,
      );
      expect(
        manifest.assess(
          installedPlatform: RongYinReleasePlatform.android,
          installedChannel: RongYinReleaseChannel.stable,
          installedVersion: '1.26.1220',
          installedBuild: 115,
        ),
        RongYinUpdateDecision.channelMismatch,
      );
    });

    test('rejects non-HTTPS update destinations', () {
      expect(
        () => RongYinVersionReleaseManifest(
          platform: RongYinReleasePlatform.android,
          channel: RongYinReleaseChannel.beat,
          latestVersion: '1.0.0',
          latestBuild: 1,
          urgency: RongYinUpdateUrgency.normal,
          releaseNotes: '',
          downloadUri: Uri.parse('http://example.invalid/app.apk'),
        ),
        throwsArgumentError,
      );
    });


    test('rejects a minimum supported build newer than the latest release', () {
      expect(
        () => RongYinVersionReleaseManifest(
          platform: RongYinReleasePlatform.android,
          channel: RongYinReleaseChannel.beat,
          latestVersion: '1.0.0',
          latestBuild: 10,
          minimumSupportedVersion: '1.0.0',
          minimumSupportedBuild: 11,
          urgency: RongYinUpdateUrgency.normal,
          releaseNotes: '',
        ),
        throwsArgumentError,
      );
    });

    test('rejects an invalid publishedAt timestamp', () {
      expect(
        () => RongYinVersionReleaseManifest.decode('''
{
  "platform": "android",
  "channel": "beat",
  "latestVersion": "1.0.0",
  "latestBuild": 1,
  "urgency": "normal",
  "releaseNotes": "",
  "publishedAt": "not-a-date"
}
'''),
        throwsFormatException,
      );
    });

    test('round-trips a release manifest', () {
      final decoded = RongYinVersionReleaseManifest.fromJson(manifest.toJson());
      expect(decoded.latestVersion, manifest.latestVersion);
      expect(decoded.latestBuild, manifest.latestBuild);
      expect(decoded.platform, manifest.platform);
    });
  });
}
