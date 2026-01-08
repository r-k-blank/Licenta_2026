class Activity {
  final String id;
  final String title;
  final DateTime time;
  final String type;
  // 👇 Câmpuri noi
  final double latitude;
  final double longitude;

  Activity({
    required this.id,
    required this.title,
    required this.time,
    this.type = 'other',
    required this.latitude,  // Obligatoriu
    required this.longitude, // Obligatoriu
  });

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'time': time.toIso8601String(),
      'type': type,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  factory Activity.fromJson(Map<String, dynamic> json, String id) {
    return Activity(
      id: id,
      title: json['title'] ?? '',
      time: DateTime.tryParse(json['time'] ?? '') ?? DateTime.now(),
      type: json['type'] ?? 'other',
      // Default la 0.0 dacă nu există (pentru compatibilitate)
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
    );
  }
}