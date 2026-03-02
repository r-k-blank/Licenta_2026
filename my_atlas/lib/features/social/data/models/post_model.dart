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
  final int commentsCount;
  final List<String> likedBy;
  final bool isLiked; // Adăugat pentru a urmări dacă userul curent a dat like
  final DateTime timestamp;
  final String country;
  final String type;
  final bool isPrivate;
  final bool isSaved;
  final List<String> hashtags;

  PostModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhoto,
    required this.items,
    required this.mainTitle,
    required this.likes,
    this.commentsCount = 0,
    required this.likedBy,
    this.isLiked = false,
    required this.timestamp,
    this.country = 'Unknown',
    this.type = 'single',
    this.isPrivate = false,
    this.isSaved = false,
    this.hashtags = const [],
  });

  /// Factory pentru parsing din JSON (backend NestJS)
  factory PostModel.fromJson(Map<String, dynamic> json) {
    return PostModel.fromMap(json, json['id'] ?? '');
  }

  /// Factory unificat pentru parsing
  factory PostModel.fromMap(Map<String, dynamic> data, String id) {
    List<PostItem> parsedItems = [];
    if (data['items'] != null) {
      parsedItems = (data['items'] as List)
          .map((item) => PostItem.fromMap(item as Map<String, dynamic>))
          .toList();
    }

    // Parse timestamp - suportă atât String cât și alte formate
    DateTime parsedTimestamp;
    final timestampData = data['timestamp'] ?? data['createdAt'];
    if (timestampData is String) {
      parsedTimestamp = DateTime.tryParse(timestampData) ?? DateTime.now();
    } else if (timestampData is DateTime) {
      parsedTimestamp = timestampData;
    } else {
      parsedTimestamp = DateTime.now();
    }

    return PostModel(
      id: id,
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? 'Unknown',
      userPhoto: data['userPhoto'] ?? '',
      items: parsedItems,
      mainTitle: data['mainTitle'] ?? '',
      likes: data['likes'] ?? data['likesCount'] ?? 0,
      commentsCount: data['commentsCount'] ?? 0,
      likedBy: List<String>.from(data['likedBy'] ?? []),
      isLiked: data['isLiked'] ?? false,
      timestamp: parsedTimestamp,
      country: data['country'] ?? 'Unknown',
      type: data['type'] ?? 'single',
      isPrivate: data['isPrivate'] ?? false,
      isSaved: data['isSaved'] ?? false,
      hashtags: List<String>.from(data['hashtags'] ?? const []),
    );
  }

  /// Conversie în Map pentru salvare
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'userPhoto': userPhoto,
      'items': items.map((i) => i.toMap()).toList(),
      'mainTitle': mainTitle,
      'likes': likes,
      'commentsCount': commentsCount,
      'likedBy': likedBy,
      'isLiked': isLiked,
      'timestamp': timestamp.toIso8601String(),
      'country': country,
      'type': type,
      'isPrivate': isPrivate,
      'isSaved': isSaved,
      'hashtags': hashtags,
    };
  }
}
