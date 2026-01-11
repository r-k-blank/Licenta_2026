class Activity {
  final String id;
  final String title;
  final String? description;
  final DateTime time;
  final String type;
  final double latitude;
  final double longitude;
  final String? imageUrl;

  Activity({
    required this.id,
    required this.title,
    this.description,
    required this.time,
    this.type = 'other',
    required this.latitude,
    required this.longitude,
    this.imageUrl,
  });

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'time': time.toIso8601String(),
      'type': type,
      'latitude': latitude,
      'longitude': longitude,
      'imageUrl': imageUrl,
    };
  }

  factory Activity.fromJson(Map<String, dynamic> json, String id) {
    return Activity(
      id: id,
      title: json['title'] ?? '',
      description: json['description'],
      time: DateTime.tryParse(json['time'] ?? '') ?? DateTime.now(),
      type: json['type'] ?? 'other',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      imageUrl: json['imageUrl'],
    );
  }
}