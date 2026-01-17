import 'dart:io';
import '../../../../core/services/api_service.dart';
import '../../../../core/services/upload_api_service.dart';
import '../models/post_model.dart';

/// Serviciu pentru API calls către backend pentru posturi
/// Înlocuiește Firebase Firestore
class PostApiService {
  final ApiService _api = ApiService();
  final UploadApiService _uploadService = UploadApiService();

  // ===== GET COMMUNITY FEED =====
  Future<List<PostModel>> getCommunityFeed() async {
    try {
      final response = await _api.get('/posts/feed');
      
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((json) => _parsePost(json)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [PostAPI] getCommunityFeed error: $e');
      return [];
    }
  }

  // ===== GET TRENDING FEED =====
  Future<List<PostModel>> getTrendingFeed() async {
    try {
      final response = await _api.get('/posts/trending');
      
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((json) => _parsePost(json)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [PostAPI] getTrendingFeed error: $e');
      return [];
    }
  }

  // ===== GET USER POSTS =====
  Future<List<PostModel>> getUserPosts(String userId) async {
    try {
      final response = await _api.get('/posts/user/$userId');
      
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((json) => _parsePost(json)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [PostAPI] getUserPosts error: $e');
      return [];
    }
  }

  // ===== GET MY POSTS =====
  Future<List<PostModel>> getMyPosts() async {
    try {
      final response = await _api.get('/posts/me');
      
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((json) => _parsePost(json)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [PostAPI] getMyPosts error: $e');
      return [];
    }
  }

  // ===== CREATE POST (SINGLE IMAGE) =====
  Future<PostModel?> createPost({
    required File imageFile,
    required String description,
    required String location,
    required double latitude,
    required double longitude,
    required String country,
  }) async {
    try {
      // 1. Upload image to MinIO
      final imageUrl = await _uploadService.uploadImage(imageFile, folder: 'posts');
      if (imageUrl == null) {
        throw Exception('Image upload failed');
      }

      // 2. Create post
      final response = await _api.post('/posts', data: {
        'mainTitle': description.isNotEmpty ? description : 'New Post',
        'type': 'single',
        'country': country,
        'items': [{
          'imageUrl': imageUrl,
          'locationName': location,
          'description': description,
          'latitude': latitude,
          'longitude': longitude,
        }],
      });

      if (response.statusCode == 200 || response.statusCode == 201) {
        return _parsePost(response.data);
      }
      return null;
    } catch (e) {
      print('❌ [PostAPI] createPost error: $e');
      return null;
    }
  }

  // ===== CREATE JOURNEY (MULTIPLE IMAGES) =====
  Future<PostModel?> createJourney({
    required String title,
    required List<PostItemData> items,
    required String country,
  }) async {
    try {
      // 1. Upload all images
      final List<Map<String, dynamic>> uploadedItems = [];
      
      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        String? imageUrl;
        
        if (item.imageFile != null) {
          imageUrl = await _uploadService.uploadImage(item.imageFile!, folder: 'posts');
          if (imageUrl == null) continue;
        } else {
          imageUrl = item.imageUrl;
        }

        uploadedItems.add({
          'imageUrl': imageUrl,
          'locationName': item.locationName,
          'description': item.description,
          'latitude': item.latitude,
          'longitude': item.longitude,
          'orderIndex': i,
        });
      }

      if (uploadedItems.isEmpty) {
        throw Exception('No images uploaded');
      }

      // 2. Create journey post
      final response = await _api.post('/posts', data: {
        'mainTitle': title,
        'type': 'journey',
        'country': country,
        'items': uploadedItems,
      });

      if (response.statusCode == 200 || response.statusCode == 201) {
        return _parsePost(response.data);
      }
      return null;
    } catch (e) {
      print('❌ [PostAPI] createJourney error: $e');
      return null;
    }
  }

  // ===== LIKE POST =====
  Future<bool> likePost(String postId) async {
    try {
      final response = await _api.post('/posts/$postId/like');
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print('❌ [PostAPI] likePost error: $e');
      return false;
    }
  }

  // ===== UNLIKE POST =====
  Future<bool> unlikePost(String postId) async {
    try {
      final response = await _api.delete('/posts/$postId/like');
      return response.statusCode == 200;
    } catch (e) {
      print('❌ [PostAPI] unlikePost error: $e');
      return false;
    }
  }

  // ===== DELETE POST =====
  Future<bool> deletePost(String postId) async {
    try {
      final response = await _api.delete('/posts/$postId');
      return response.statusCode == 200;
    } catch (e) {
      print('❌ [PostAPI] deletePost error: $e');
      return false;
    }
  }

  // ===== UPDATE POST =====
  Future<PostModel?> updatePost(String postId, {
    String? title,
    String? country,
  }) async {
    try {
      final response = await _api.patch('/posts/$postId', data: {
        if (title != null) 'mainTitle': title,
        if (country != null) 'country': country,
      });

      if (response.statusCode == 200) {
        return _parsePost(response.data);
      }
      return null;
    } catch (e) {
      print('❌ [PostAPI] updatePost error: $e');
      return null;
    }
  }

  // ===== HELPER: Parse post from JSON =====
  PostModel _parsePost(Map<String, dynamic> json) {
    final items = (json['items'] as List<dynamic>?)
        ?.map((item) => PostItem(
              imageUrl: item['imageUrl'] ?? '',
              locationName: item['locationName'] ?? '',
              description: item['description'] ?? '',
              latitude: (item['latitude'] as num?)?.toDouble() ?? 0.0,
              longitude: (item['longitude'] as num?)?.toDouble() ?? 0.0,
            ))
        .toList() ?? [];

    return PostModel(
      id: json['id'] ?? '',
      userId: json['userId'] ?? '',
      userName: json['userName'] ?? 'Unknown',
      userPhoto: json['userPhoto'] ?? '',
      items: items,
      mainTitle: json['mainTitle'] ?? '',
      likes: json['likes'] ?? 0,
      commentsCount: json['commentsCount'] ?? 0,
      likedBy: [], // Backend nu trimite lista completă, doar isLiked
      isLiked: json['isLiked'] ?? false,
      timestamp: DateTime.tryParse(json['timestamp'] ?? json['createdAt'] ?? '') ?? DateTime.now(),
      country: json['country'] ?? 'Unknown',
      type: json['type'] ?? 'single',
      isPrivate: json['isPrivate'] ?? false,
    );
  }
}

/// Helper class pentru crearea journey-urilor
class PostItemData {
  final File? imageFile;
  final String? imageUrl;
  final String locationName;
  final String description;
  final double latitude;
  final double longitude;

  PostItemData({
    this.imageFile,
    this.imageUrl,
    required this.locationName,
    required this.description,
    this.latitude = 0.0,
    this.longitude = 0.0,
  });
}

/// Instanță globală
final postApiService = PostApiService();
