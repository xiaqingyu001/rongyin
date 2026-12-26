enum MusicSourceType {
  local,
  platform,
  userUpload;

  static MusicSourceType fromJson(Object? value) {
    return MusicSourceType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => MusicSourceType.local,
    );
  }
}

/// Cross-platform metadata for a RongYin library entry.
///
/// The original v1 fields (id/name/location/size/importedAt) remain stable so
/// existing local libraries can be read without a destructive migration.
class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.name,
    required this.location,
    required this.size,
    required this.importedAt,
    this.sourceType = MusicSourceType.local,
    this.artist,
    this.album,
    this.durationMs,
    this.mimeType,
    this.artworkLocation,
  });

  final String id;
  final String name;

  /// Platform-specific local locator or a server-provided playable URL.
  /// Do not treat this value as a public URL unless sourceType says so.
  final String location;
  final int size;
  final int importedAt;
  final MusicSourceType sourceType;
  final String? artist;
  final String? album;
  final int? durationMs;
  final String? mimeType;
  final String? artworkLocation;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'location': location,
        'size': size,
        'importedAt': importedAt,
        'sourceType': sourceType.name,
        if (artist != null) 'artist': artist,
        if (album != null) 'album': album,
        if (durationMs != null) 'durationMs': durationMs,
        if (mimeType != null) 'mimeType': mimeType,
        if (artworkLocation != null) 'artworkLocation': artworkLocation,
      };

  factory MusicTrack.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawLocation = json['location'];
    if (rawId is! String || rawId.trim().isEmpty ||
        rawLocation is! String || rawLocation.isEmpty) {
      throw const FormatException('音乐条目缺少有效的 id 或 location。');
    }

    String? optionalString(String key) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty ? value.trim() : null;
    }

    int? optionalInt(String key) {
      final value = json[key];
      return value is num && value >= 0 ? value.toInt() : null;
    }

    return MusicTrack(
      id: rawId,
      name: optionalString('name') ?? '未命名音频',
      location: rawLocation,
      size: (json['size'] as num?)?.toInt() ?? 0,
      importedAt: (json['importedAt'] as num?)?.toInt() ?? 0,
      sourceType: MusicSourceType.fromJson(json['sourceType']),
      artist: optionalString('artist'),
      album: optionalString('album'),
      durationMs: optionalInt('durationMs'),
      mimeType: optionalString('mimeType'),
      artworkLocation: optionalString('artworkLocation'),
    );
  }
}
