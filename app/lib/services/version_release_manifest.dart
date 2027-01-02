import 'dart:convert';

enum RongYinReleasePlatform { android, harmonyOS, ios, web }

enum RongYinReleaseChannel { beat, stable }

enum RongYinUpdateUrgency { normal, recommended, critical }

enum RongYinUpdateDecision { current, updateAvailable, forceUpdate, channelMismatch }

class RongYinVersionNumber implements Comparable<RongYinVersionNumber> {
  RongYinVersionNumber._(this.parts);

  final List<int> parts;

  factory RongYinVersionNumber.parse(String value) {
    final text = value.trim();
    if (!RegExp(r'^\d+(?:\.\d+){1,3}$').hasMatch(text)) {
      throw FormatException('Invalid version number: $value');
    }
    return RongYinVersionNumber._(
      text.split('.').map((part) => int.parse(part)).toList(growable: false),
    );
  }

  @override
  int compareTo(RongYinVersionNumber other) {
    final length = parts.length > other.parts.length
        ? parts.length
        : other.parts.length;
    for (var i = 0; i < length; i++) {
      final left = i < parts.length ? parts[i] : 0;
      final right = i < other.parts.length ? other.parts[i] : 0;
      if (left != right) return left.compareTo(right);
    }
    return 0;
  }

  @override
  String toString() => parts.join('.');
}

class RongYinVersionReleaseManifest {
  RongYinVersionReleaseManifest({
    required this.platform,
    required this.channel,
    required this.latestVersion,
    required this.latestBuild,
    required this.urgency,
    required this.releaseNotes,
    this.minimumSupportedVersion,
    this.minimumSupportedBuild,
    this.downloadUri,
    this.storeUri,
    this.publishedAt,
  }) {
    final latest = RongYinVersionNumber.parse(latestVersion);
    if (latestBuild < 0) {
      throw ArgumentError.value(latestBuild, 'latestBuild');
    }
    if ((minimumSupportedVersion == null) != (minimumSupportedBuild == null)) {
      throw ArgumentError(
        'Minimum supported version and build must be provided together.',
      );
    }
    if (minimumSupportedVersion != null) {
      final minimum = RongYinVersionNumber.parse(minimumSupportedVersion!);
      if (minimumSupportedBuild! < 0) {
        throw ArgumentError.value(minimumSupportedBuild, 'minimumSupportedBuild');
      }
      if (_compare(minimum, minimumSupportedBuild!, latest, latestBuild) > 0) {
        throw ArgumentError('Minimum supported build cannot exceed latest release.');
      }
    }
    _validateHttpsUri(downloadUri, 'downloadUri');
    _validateHttpsUri(storeUri, 'storeUri');
  }

  final RongYinReleasePlatform platform;
  final RongYinReleaseChannel channel;
  final String latestVersion;
  final int latestBuild;
  final String? minimumSupportedVersion;
  final int? minimumSupportedBuild;
  final RongYinUpdateUrgency urgency;
  final String releaseNotes;
  final Uri? downloadUri;
  final Uri? storeUri;
  final DateTime? publishedAt;

  RongYinUpdateDecision assess({
    required RongYinReleasePlatform installedPlatform,
    required RongYinReleaseChannel installedChannel,
    required String installedVersion,
    required int installedBuild,
  }) {
    if (platform != installedPlatform || channel != installedChannel) {
      return RongYinUpdateDecision.channelMismatch;
    }
    final installed = RongYinVersionNumber.parse(installedVersion);
    final latest = RongYinVersionNumber.parse(latestVersion);
    final belowMinimum = minimumSupportedVersion != null &&
        _compare(installed, installedBuild,
                RongYinVersionNumber.parse(minimumSupportedVersion!),
                minimumSupportedBuild!) <
            0;
    if (belowMinimum) return RongYinUpdateDecision.forceUpdate;
    if (_compare(installed, installedBuild, latest, latestBuild) < 0) {
      return RongYinUpdateDecision.updateAvailable;
    }
    return RongYinUpdateDecision.current;
  }

  Map<String, Object?> toJson() => {
        'platform': platform.name,
        'channel': channel.name,
        'latestVersion': latestVersion,
        'latestBuild': latestBuild,
        if (minimumSupportedVersion != null)
          'minimumSupportedVersion': minimumSupportedVersion,
        if (minimumSupportedBuild != null)
          'minimumSupportedBuild': minimumSupportedBuild,
        'urgency': urgency.name,
        'releaseNotes': releaseNotes,
        if (downloadUri != null) 'downloadUrl': downloadUri.toString(),
        if (storeUri != null) 'storeUrl': storeUri.toString(),
        if (publishedAt != null)
          'publishedAt': publishedAt!.toUtc().toIso8601String(),
      };

  factory RongYinVersionReleaseManifest.fromJson(Map<String, dynamic> json) {
    T enumValue<T extends Enum>(List<T> values, Object? value, String field) {
      if (value is String) {
        for (final item in values) {
          if (item.name == value) return item;
        }
      }
      throw FormatException('Invalid $field in release manifest.');
    }

    Uri? readUri(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is! String) throw FormatException('$key must be a URL string.');
      final uri = Uri.tryParse(value);
      _validateHttpsUri(uri, key);
      return uri;
    }

    final latestVersion = json['latestVersion'];
    final latestBuild = json['latestBuild'];
    final notes = json['releaseNotes'];
    final minVersion = json['minimumSupportedVersion'];
    final minBuild = json['minimumSupportedBuild'];
    final published = json['publishedAt'];
    if (latestVersion is! String ||
        latestBuild is! int ||
        notes is! String ||
        (minVersion != null && minVersion is! String) ||
        (minBuild != null && minBuild is! int) ||
        (published != null && published is! String)) {
      throw const FormatException('Invalid release manifest fields.');
    }

    final publishedAt = published == null
        ? null
        : DateTime.tryParse(published as String);
    if (published != null && publishedAt == null) {
      throw const FormatException('publishedAt must be a valid ISO-8601 date.');
    }

    return RongYinVersionReleaseManifest(
      platform: enumValue(RongYinReleasePlatform.values, json['platform'], 'platform'),
      channel: enumValue(RongYinReleaseChannel.values, json['channel'], 'channel'),
      latestVersion: latestVersion,
      latestBuild: latestBuild,
      minimumSupportedVersion: minVersion as String?,
      minimumSupportedBuild: minBuild as int?,
      urgency: enumValue(RongYinUpdateUrgency.values, json['urgency'], 'urgency'),
      releaseNotes: notes,
      downloadUri: readUri('downloadUrl'),
      storeUri: readUri('storeUrl'),
      publishedAt: publishedAt,
    );
  }

  static int _compare(
    RongYinVersionNumber leftVersion,
    int leftBuild,
    RongYinVersionNumber rightVersion,
    int rightBuild,
  ) {
    final versionResult = leftVersion.compareTo(rightVersion);
    return versionResult == 0 ? leftBuild.compareTo(rightBuild) : versionResult;
  }

  static void _validateHttpsUri(Uri? uri, String field) {
    if (uri == null) return;
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort) {
      throw ArgumentError.value(uri, field, 'must be a valid HTTPS URL');
    }
  }

  static RongYinVersionReleaseManifest decode(String source) {
    final value = jsonDecode(source);
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Release manifest must be a JSON object.');
    }
    return RongYinVersionReleaseManifest.fromJson(value);
  }
}
