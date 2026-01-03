import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/trip.dart';

class TripModel extends Trip {
  const TripModel({
    required super.id,
    required super.title,
    required super.startDate,
    required super.imageUrl,
    required super.budget,
  });

  // Din Firebase în Dart
  factory TripModel.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TripModel(
      id: doc.id,
      title: data['title'] ?? 'Untitled Trip',
      // Convertim Timestamp-ul din Firebase în DateTime
      startDate: (data['startDate'] as Timestamp).toDate(),
      imageUrl: data['imageUrl'] ?? 'https://images.unsplash.com/photo-1476514525535-07fb3b4ae5f1',
      budget: (data['budget'] as num?)?.toDouble() ?? 0.0,
    );
  }

  // Din Dart în Firebase
  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'startDate': Timestamp.fromDate(startDate),
      'imageUrl': imageUrl,
      'budget': budget,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}