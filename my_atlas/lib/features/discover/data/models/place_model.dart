class PlaceModel {
  final String id;
  final String name;
  final String type;
  final String category;
  final double latitude;
  final double longitude;
  final double distanceMeters;
  final double popularityScore;

  PlaceModel({
    required this.id,
    required this.name,
    required this.type,
    this.category = 'other',
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    this.popularityScore = 0,
  });

  factory PlaceModel.fromJson(Map<String, dynamic> json) {
    // Safely parse ID (can be string or number from PostGIS)
    String id;
    if (json['id'] == null) {
      id = 'unknown_${DateTime.now().millisecondsSinceEpoch}';
    } else if (json['id'] is int) {
      id = json['id'].toString();
    } else {
      id = json['id'] as String;
    }

    return PlaceModel(
      id: id,
      name: json['name'] as String? ?? 'Unknown Place',
      type: json['type'] as String? ?? 'point',
      category: json['category'] as String? ?? 'other',
      // PostGIS might return strings or numbers depending on driver, safest to parse
      latitude: _parseDouble(json['latitude']) ?? 0.0,
      longitude: _parseDouble(json['longitude']) ?? 0.0,
      // distance_meters comes from ST_DistanceSphere
      distanceMeters: _parseDouble(json['distance_meters']) ?? 0.0,
      popularityScore: _parseDouble(json['popularity_score']) ?? 0.0,
    );
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    if (value is num) return value.toDouble();
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlaceModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
