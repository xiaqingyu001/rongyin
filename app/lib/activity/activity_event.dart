enum ActivityEventStatus { draft, pendingReview, published, ongoing, completed, rejected, cancelled, postponed }

class ActivityEvent {
  const ActivityEvent({
    required this.id,
    required this.title,
    required this.category,
    required this.region,
    required this.city,
    required this.venue,
    required this.startAt,
    required this.endAt,
    required this.organizerName,
    required this.description,
    this.status = ActivityEventStatus.draft,
    this.registrationRules = '',
    this.capacity,
    this.registrationDeadline,
    this.requirements = '',
    this.contactInfo = '',
    this.coverImageBase64,
  });

  final String id;
  final String title;
  final String category;
  final String region;
  final String city;
  final String venue;
  final DateTime startAt;
  final DateTime endAt;
  final String organizerName;
  final String description;
  final ActivityEventStatus status;
  final String registrationRules;
  final int? capacity;
  final DateTime? registrationDeadline;
  final String requirements;
  final String contactInfo;
  final String? coverImageBase64;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'category': category,
    'region': region,
    'city': city,
    'venue': venue,
    'startAt': startAt.toIso8601String(),
    'endAt': endAt.toIso8601String(),
    'organizerName': organizerName,
    'description': description,
    'status': status.name,
    'registrationRules': registrationRules,
    'capacity': capacity,
    'registrationDeadline': registrationDeadline?.toIso8601String(),
    'requirements': requirements,
    'contactInfo': contactInfo,
    'coverImageBase64': coverImageBase64,
  };

  factory ActivityEvent.fromJson(Map<String, Object?> json) {
    final statusName = json['status'] as String? ?? 'draft';
    final status = ActivityEventStatus.values.firstWhere(
      (value) => value.name == statusName,
      orElse: () => ActivityEventStatus.draft,
    );
    return ActivityEvent(
      id: json['id'] as String,
      title: json['title'] as String,
      category: json['category'] as String? ?? '兽聚',
      region: json['region'] as String? ?? '中国大陆',
      city: json['city'] as String? ?? '',
      venue: json['venue'] as String? ?? '',
      startAt: DateTime.parse(json['startAt'] as String),
      endAt: DateTime.parse(json['endAt'] as String),
      organizerName: json['organizerName'] as String? ?? '',
      description: json['description'] as String? ?? '',
      status: status,
      registrationRules: json['registrationRules'] as String? ?? '',
      capacity: (json['capacity'] as num?)?.toInt(),
      registrationDeadline: json['registrationDeadline'] == null
          ? null
          : DateTime.tryParse(json['registrationDeadline'] as String),
      requirements: json['requirements'] as String? ?? '',
      contactInfo: json['contactInfo'] as String? ?? '',
      coverImageBase64: json['coverImageBase64'] as String?,
    );
  }
}
