import '../../domain/entities/trip.dart';

class TripModel extends Trip {
  const TripModel({
    required super.id,
    required super.title,
    required super.startDate,
    required super.imageUrl,
    required super.budget,
  });

  // Din JSON în Dart (pentru API)
  factory TripModel.fromJson(Map<String, dynamic> json) {
    return TripModel(
      id: json['id'] ?? '',
      title: json['title'] ?? 'Untitled Trip',
      startDate: DateTime.parse(json['startDate']),
      imageUrl: json['imageUrl'] ?? 'https://images.unsplash.com/photo-1476514525535-07fb3b4ae5f1',
      budget: (json['budget'] as num?)?.toDouble() ?? 0.0,
    );
  }

  // Din Dart în JSON (pentru API)
  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'startDate': startDate.toIso8601String(),
      'imageUrl': imageUrl,
      'budget': budget,
    };
  }
}