class Place {
  Place({
    required this.id,
    required this.name,
    required this.photoPaths,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
    this.city,
    this.note,
  });

  final String id;
  final String name;
  final String? city;
  final String? note;
  final List<String> photoPaths;
  final double latitude;
  final double longitude;
  final DateTime createdAt;

  String? get coverPhoto => photoPaths.isEmpty ? null : photoPaths.first;

  Place copyWith({
    String? name,
    String? city,
    String? note,
    List<String>? photoPaths,
    double? latitude,
    double? longitude,
  }) {
    return Place(
      id: id,
      name: name ?? this.name,
      city: city ?? this.city,
      note: note ?? this.note,
      photoPaths: photoPaths ?? List<String>.from(this.photoPaths),
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'city': city,
      'note': note,
      'photoPaths': photoPaths,
      'latitude': latitude,
      'longitude': longitude,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Place.fromJson(Map<String, dynamic> json) {
    final storedPhotos = (json['photoPaths'] as List<dynamic>?)
            ?.whereType<String>()
            .toList() ??
        <String>[];
    final legacyImagePath = json['imagePath'] as String?;
    final photoPaths = [
      if (legacyImagePath != null && storedPhotos.isEmpty) legacyImagePath,
      ...storedPhotos,
    ];

    return Place(
      id: json['id'] as String,
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? json['name'] as String
          : 'Sans nom',
      city: json['city'] as String?,
      note: json['note'] as String?,
      photoPaths: photoPaths,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
              DateTime.now(),
    );
  }
}
