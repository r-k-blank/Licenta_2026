class Activity {
  final String id;
  final String title;
  final DateTime time;
  final String type; // 'museum', 'food', 'transport' - pentru iconițe

  Activity({
    required this.id,
    required this.title,
    required this.time,
    this.type = 'other',
  });

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'time': time.toIso8601String(), // Salvăm ca text simplu
      'type': type,
    };
  }

  factory Activity.fromJson(Map<String, dynamic> json, String id) {
    return Activity(
      id: id,
      title: json['title'] ?? '',
      time: DateTime.tryParse(json['time'] ?? '') ?? DateTime.now(),
      type: json['type'] ?? 'other',
    );
  }
}