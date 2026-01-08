import 'package:cloud_firestore/cloud_firestore.dart';

class PostItem {
  final String imageUrl;
  final String locationName;
  final String description;
  final double latitude;
  final double longitude;

  PostItem({
    required this.imageUrl,
    required this.locationName,
    required this.description,
    this.latitude = 0.0,
    this.longitude = 0.0,
  });

  factory PostItem.fromMap(Map<String, dynamic> map) {
    return PostItem(
      imageUrl: map['imageUrl'] ?? '',
      locationName: map['locationName'] ?? '',
      description: map['description'] ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'imageUrl': imageUrl,
      'locationName': locationName,
      'description': description,
      'latitude': latitude,
      'longitude': longitude,
    };
  }
}

class PostModel {
  final String id;
  final String userId;
  final String userName;
  final String userPhoto;
  final List<PostItem> items;
  final String mainTitle;
  final int likes;
  final List<String> likedBy;
  final DateTime timestamp;
  final String country;
  final String type;
  final bool isPrivate; // 👈 CÂMP NOU

  PostModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhoto,
    required this.items,
    required this.mainTitle,
    required this.likes,
    required this.likedBy,
    required this.timestamp,
    this.country = 'Unknown',
    this.type = 'single',
    this.isPrivate = false, // 👈
  });

  factory PostModel.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    
    List<PostItem> parsedItems = [];
    if (data['items'] != null) {
      parsedItems = (data['items'] as List)
          .map((item) => PostItem.fromMap(item as Map<String, dynamic>))
          .toList();
    }

    return PostModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? 'Unknown',
      userPhoto: data['userPhoto'] ?? '',
      items: parsedItems,
      mainTitle: data['mainTitle'] ?? '',
      likes: data['likes'] ?? 0,
      likedBy: List<String>.from(data['likedBy'] ?? []), 
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      country: data['country'] ?? 'Unknown',
      type: data['type'] ?? 'single',
      isPrivate: data['isPrivate'] ?? false, // 👈 Citim din DB
    );
  }
}