/// Persistent metadata for one locally imported audio track.
///
/// The JSON shape remains backward compatible: older library entries without
/// audioInfo continue to load and are not rewritten until saved.
class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.name,
    required this.location,
    required this.size,
    required this.importedAt,
    this.audioInfo,
  });

  final String id;
  final String name;
  final String location;
  final int size;
  final int importedAt;
  final Map<String, dynamic>? audioInfo;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'location': location,
    'size': size,
    'importedAt': importedAt,
    if (audioInfo != null) 'audioInfo': audioInfo,
  };

  factory MusicTrack.fromJson(Map<String, dynamic> json) => MusicTrack(
    id: json['id'] as String,
    name: json['name'] as String? ?? '未命名音频',
    location: json['location'] as String,
    size: (json['size'] as num?)?.toInt() ?? 0,
    importedAt: (json['importedAt'] as num?)?.toInt() ?? 0,
    audioInfo: json['audioInfo'] is Map
        ? Map<String, dynamic>.from(json['audioInfo'] as Map)
        : null,
  );
}
