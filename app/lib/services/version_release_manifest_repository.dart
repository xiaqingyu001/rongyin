import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'version_release_manifest.dart';

/// Fetches a platform-specific release manifest from a trusted HTTPS endpoint.
///
/// The endpoint is supplied by the application build/deployment configuration;
/// this class does not assume a production API hostname.
class RongYinVersionReleaseManifestRepository {
  RongYinVersionReleaseManifestRepository({
    required this.endpoint,
    required this.platform,
    required this.channel,
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
    this.maxResponseBytes = 64 * 1024,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null {
    if (endpoint.scheme != 'https' ||
        endpoint.host.isEmpty ||
        endpoint.userInfo.isNotEmpty ||
        endpoint.hasPort) {
      throw ArgumentError.value(
        endpoint,
        'endpoint',
        'Release manifest endpoint must be a valid HTTPS URL.',
      );
    }
    if (timeout <= Duration.zero || maxResponseBytes <= 0) {
      throw ArgumentError('Timeout and response size limit must be positive.');
    }
  }

  final Uri endpoint;
  final RongYinReleasePlatform platform;
  final RongYinReleaseChannel channel;
  final Duration timeout;
  final int maxResponseBytes;
  final http.Client _client;
  final bool _ownsClient;

  Future<RongYinVersionReleaseManifest> fetch() async {
    final response = await _client
        .get(endpoint, headers: const {'accept': 'application/json'})
        .timeout(timeout);

    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'Release manifest request failed with status ${response.statusCode}.',
        uri: endpoint,
      );
    }

    final bytes = utf8.encode(response.body);
    if (bytes.length > maxResponseBytes) {
      throw const FormatException('Release manifest response is too large.');
    }

    final manifest = RongYinVersionReleaseManifest.decode(response.body);
    if (manifest.platform != platform || manifest.channel != channel) {
      throw const FormatException(
        'Release manifest platform or channel does not match this client.',
      );
    }
    return manifest;
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
