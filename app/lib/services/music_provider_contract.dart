/// Provider-neutral contracts for external music integrations.
///
/// This layer contains metadata and capability declarations only. It never
/// carries playable media URLs, cookies, passwords, refresh tokens, or other
/// provider credentials. A provider must be backed by an explicitly permitted
/// official API, SDK, or embed before a capability can be marked supported.
enum RongYinProviderCapability {
  catalogSearch,
  playlistImport,
  accountAuthorization,
  playback,
  entitlementLookup,
}

enum RongYinProviderCapabilityState {
  supported,
  unsupported,
  authorizationRequired,
  serverConfigurationRequired,
}

enum RongYinProviderAccountState {
  disconnected,
  connected,
  expired,
  unknown,
}

enum RongYinPlaylistImportState {
  queued,
  running,
  completed,
  partiallyCompleted,
  failed,
  cancelled,
}

class RongYinProviderCapabilityDeclaration {
  const RongYinProviderCapabilityDeclaration({
    required this.capability,
    required this.state,
    this.reason,
  });

  final RongYinProviderCapability capability;
  final RongYinProviderCapabilityState state;
  final String? reason;

  bool get isAvailable => state == RongYinProviderCapabilityState.supported;
}

class RongYinMusicProviderDescriptor {
  RongYinMusicProviderDescriptor({
    required this.id,
    required this.displayName,
    required Iterable<RongYinProviderCapabilityDeclaration> capabilities,
  }) : capabilities = Map.unmodifiable({
          for (final item in capabilities) item.capability: item,
        }) {
    if (id.trim().isEmpty || displayName.trim().isEmpty) {
      throw ArgumentError('Provider id and display name must not be empty.');
    }
  }

  final String id;
  final String displayName;
  final Map<RongYinProviderCapability, RongYinProviderCapabilityDeclaration>
      capabilities;

  RongYinProviderCapabilityDeclaration capability(
    RongYinProviderCapability value,
  ) =>
      capabilities[value] ??
      RongYinProviderCapabilityDeclaration(
        capability: value,
        state: RongYinProviderCapabilityState.unsupported,
        reason: 'This provider capability has not been implemented.',
      );
}

class RongYinProviderTrackMetadata {
  RongYinProviderTrackMetadata({
    required this.providerId,
    required this.providerTrackId,
    required this.title,
    required Iterable<String> artists,
    this.album,
    this.duration,
    this.artworkUri,
  }) : artists = List.unmodifiable(
          artists.map((artist) => artist.trim()).where((artist) => artist.isNotEmpty),
        ) {
    if (providerId.trim().isEmpty ||
        providerTrackId.trim().isEmpty ||
        title.trim().isEmpty) {
      throw ArgumentError('Provider track identity and title are required.');
    }
    if (duration != null && duration!.isNegative) {
      throw ArgumentError.value(duration, 'duration');
    }
    if (artworkUri != null &&
        (artworkUri!.scheme != 'https' || artworkUri!.host.isEmpty)) {
      throw ArgumentError.value(artworkUri, 'artworkUri',
          'Artwork must use a valid HTTPS URL.');
    }
  }

  final String providerId;
  final String providerTrackId;
  final String title;
  final List<String> artists;
  final String? album;
  final Duration? duration;
  final Uri? artworkUri;
}

class RongYinPlaylistImportJob {
  const RongYinPlaylistImportJob({
    required this.id,
    required this.providerId,
    required this.sourceUri,
    required this.state,
    required this.createdAt,
    this.updatedAt,
    this.importedCount = 0,
    this.skippedCount = 0,
    this.errorCode,
    this.message,
  });

  final String id;
  final String providerId;
  final Uri sourceUri;
  final RongYinPlaylistImportState state;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final int importedCount;
  final int skippedCount;
  final String? errorCode;
  final String? message;

  bool get isTerminal => switch (state) {
        RongYinPlaylistImportState.completed ||
        RongYinPlaylistImportState.partiallyCompleted ||
        RongYinPlaylistImportState.failed ||
        RongYinPlaylistImportState.cancelled =>
          true,
        RongYinPlaylistImportState.queued ||
        RongYinPlaylistImportState.running =>
          false,
      };

  void validate() {
    if (id.trim().isEmpty || providerId.trim().isEmpty) {
      throw ArgumentError('Import job and provider identifiers are required.');
    }
    if (sourceUri.scheme != 'https' || sourceUri.host.isEmpty) {
      throw ArgumentError.value(sourceUri, 'sourceUri',
          'Playlist source must be a valid HTTPS URL.');
    }
    if (importedCount < 0 || skippedCount < 0) {
      throw ArgumentError('Import counts cannot be negative.');
    }
    if (updatedAt != null && updatedAt!.isBefore(createdAt)) {
      throw ArgumentError('updatedAt cannot be earlier than createdAt.');
    }
  }
}
