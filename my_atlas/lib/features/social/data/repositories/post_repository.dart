import 'dart:async';
import 'dart:io';
import '../datasources/post_api_service.dart';
import '../../../discover/data/datasources/places_remote_datasource.dart';
import '../../../../features/trips/domain/entities/trip.dart';
import '../../../../features/trips/domain/entities/activity.dart';
import '../models/post_model.dart';

/// Repository pentru gestionarea postărilor
/// Folosește backend-ul NestJS în loc de Firebase Firestore
class PostRepository {
  final PostApiService _postApi = PostApiService();
  final PlacesRemoteDataSource _placesService = PlacesRemoteDataSource();

  // Cache local pentru feed
  List<PostModel> _cachedFeed = [];
  final _feedController = StreamController<List<PostModel>>.broadcast();
  String? _latestCursor;
  String? _trendingCursor;
  bool _hasMoreLatest = true;
  bool _hasMoreTrending = true;

  PostRepository();

  // ===== FEED (Stream pentru compatibilitate) =====
  Stream<List<PostModel>> getCommunityFeed() {
    // Încărcăm feed-ul inițial
    _loadFeed(reset: true);
    return _feedController.stream;
  }

  Future<void> _loadFeed({bool reset = false}) async {
    try {
      if (reset) {
        _latestCursor = null;
        _hasMoreLatest = true;
      }
      if (!_hasMoreLatest && !reset) return;

      final page = await _postApi.getCommunityFeed(cursor: _latestCursor);
      if (reset) {
        _cachedFeed = page.items;
      } else {
        _cachedFeed = [..._cachedFeed, ...page.items];
      }
      _latestCursor = page.nextCursor;
      _hasMoreLatest = page.hasMore;
      _feedController.add(_cachedFeed);
    } catch (e) {
      print('❌ [PostRepo] Error loading feed: $e');
      _feedController.add([]);
    }
  }

  /// Reîmprospătează feed-ul (poate fi apelat manual)
  Future<void> refreshFeed() async {
    await _loadFeed(reset: true);
  }

  Future<List<PostModel>> loadMoreCommunityFeed() async {
    if (!_hasMoreLatest) return _cachedFeed;
    await _loadFeed(reset: false);
    return _cachedFeed;
  }

  bool get hasMoreCommunity => _hasMoreLatest;

  Future<List<PostModel>> loadInitialCommunityFeed() async {
    await _loadFeed(reset: true);
    return _cachedFeed;
  }

  // ===== TRENDING =====
  Future<List<PostModel>> getTrendingFeed({bool reset = true}) async {
    if (reset) {
      _trendingCursor = null;
      _hasMoreTrending = true;
    }
    if (!_hasMoreTrending && !reset) return _cachedFeed;

    final page = await _postApi.getTrendingFeed(cursor: _trendingCursor);
    if (reset) {
      _cachedFeed = page.items;
    } else {
      _cachedFeed = [..._cachedFeed, ...page.items];
    }
    _trendingCursor = page.nextCursor;
    _hasMoreTrending = page.hasMore;
    return _cachedFeed;
  }

  Future<List<PostModel>> loadMoreTrendingFeed() async {
    return getTrendingFeed(reset: false);
  }

  bool get hasMoreTrending => _hasMoreTrending;

  // ===== CREATE POST (SINGLE) =====
  Future<void> createPost({
    required File imageFile,
    required String description,
    required String location,
    required double latitude,
    required double longitude,
  }) async {
    // Detectăm țara via backend
    String country = "Unknown";
    if (latitude != 0) {
      country = await _placesService.getCountryFromCoordinates(latitude, longitude) ?? "Unknown";
    }

    final post = await _postApi.createPost(
      imageFile: imageFile,
      description: description,
      location: location,
      latitude: latitude,
      longitude: longitude,
      country: country,
    );

    if (post != null) {
      // Adăugăm postarea în cache și notificăm
      _cachedFeed.insert(0, post);
      _feedController.add(_cachedFeed);
    } else {
      throw Exception("Failed to create post");
    }
  }

  // ===== CREATE JOURNEY POST =====
  Future<void> createJourneyPost({
    required Trip trip,
    required Map<String, File> photos,
    required Map<String, Activity> activities,
    required Map<String, String> descriptions,
  }) async {
    Set<String> countriesFound = {};
    List<PostItemData> items = [];

    for (var entry in photos.entries) {
      final activityId = entry.key;
      final file = entry.value;
      final activity = activities[activityId]!;
      final description = descriptions[activityId] ?? "";

      items.add(PostItemData(
        imageFile: file,
        locationName: activity.title,
        description: description,
        latitude: activity.latitude,
        longitude: activity.longitude,
      ));

      // Detectăm țara via backend
      if (activity.latitude != 0) {
        String? c = await _placesService.getCountryFromCoordinates(
          activity.latitude,
          activity.longitude,
        );
        if (c != null) countriesFound.add(c);
      }
    }

    if (items.isEmpty) throw Exception("No photos to upload");

    // Determinăm țara principală
    String mainCountry = countriesFound.isNotEmpty
        ? countriesFound.first
        : "Unknown";
    if (countriesFound.length > 1) mainCountry = "Multi-Country";

    final post = await _postApi.createJourney(
      title: trip.title,
      items: items,
      country: mainCountry,
    );

    if (post != null) {
      _cachedFeed.insert(0, post);
      _feedController.add(_cachedFeed);
    } else {
      throw Exception("Failed to create journey post");
    }
  }

  // ===== CREATE JOURNEY POST FROM STATE =====
  Future<void> createJourneyFromState({
    required String title,
    required List<PostItemData> items,
  }) async {
    Set<String> countriesFound = {};

    for (var item in items) {
      if (item.latitude != 0) {
        String? c = await _placesService.getCountryFromCoordinates(
          item.latitude,
          item.longitude,
        );
        if (c != null) countriesFound.add(c);
      }
    }

    if (items.isEmpty) throw Exception("No photos to upload");

    String mainCountry = countriesFound.isNotEmpty
        ? countriesFound.first
        : "Unknown";
    if (countriesFound.length > 1) mainCountry = "Multi-Country";

    final post = await _postApi.createJourney(
      title: title,
      items: items,
      country: mainCountry,
    );

    if (post != null) {
      _cachedFeed.insert(0, post);
      _feedController.add(_cachedFeed);
    } else {
      throw Exception("Failed to create journey post");
    }
  }

  // ===== LIKE/UNLIKE =====
  Future<void> likePost(String postId, bool isLiked) async {
    if (isLiked) {
      await _postApi.likePost(postId);
    } else {
      await _postApi.unlikePost(postId);
    }

    // Actualizăm cache-ul local
    final index = _cachedFeed.indexWhere((p) => p.id == postId);
    if (index != -1) {
      final post = _cachedFeed[index];
      _cachedFeed[index] = PostModel(
        id: post.id,
        userId: post.userId,
        userName: post.userName,
        userPhoto: post.userPhoto,
        items: post.items,
        mainTitle: post.mainTitle,
        likes: isLiked ? post.likes + 1 : post.likes - 1,
        likedBy: post.likedBy, // Backend gestionează lista
        isLiked: isLiked, // Actualizăm starea like
        timestamp: post.timestamp,
        country: post.country,
        type: post.type,
        isPrivate: post.isPrivate,
        isSaved: post.isSaved,
        hashtags: post.hashtags,
      );
      _feedController.add(_cachedFeed);
    }
  }

  // ===== DELETE =====
  Future<void> deletePost(String postId) async {
    final success = await _postApi.deletePost(postId);
    if (success) {
      _cachedFeed.removeWhere((p) => p.id == postId);
      _feedController.add(_cachedFeed);
    }
  }

  // ===== UPDATE =====
  Future<void> updatePost(String postId, List<PostItem> updatedItems) async {
    await _postApi.updatePost(
      postId,
      items: updatedItems,
    );
    await _loadFeed(reset: true); // Reîncărcăm feed-ul
  }

  // ===== SAVE / UNSAVE =====
  Future<bool> toggleSavePost(String postId, bool shouldSave) async {
    final success = shouldSave
        ? await _postApi.savePost(postId)
        : await _postApi.unsavePost(postId);
    if (!success) return false;

    final index = _cachedFeed.indexWhere((p) => p.id == postId);
    if (index != -1) {
      final post = _cachedFeed[index];
      _cachedFeed[index] = PostModel(
        id: post.id,
        userId: post.userId,
        userName: post.userName,
        userPhoto: post.userPhoto,
        items: post.items,
        mainTitle: post.mainTitle,
        likes: post.likes,
        commentsCount: post.commentsCount,
        likedBy: post.likedBy,
        isLiked: post.isLiked,
        timestamp: post.timestamp,
        country: post.country,
        type: post.type,
        isPrivate: post.isPrivate,
        isSaved: shouldSave,
        hashtags: post.hashtags,
      );
      _feedController.add(_cachedFeed);
    }
    return true;
  }

  Future<bool> reportPost(String postId, {required String reason, String? details}) async {
    return _postApi.reportPost(postId, reason: reason, details: details);
  }

  Future<List<PostModel>> getSavedPosts() async {
    return _postApi.getSavedPosts();
  }

  // ===== GET POSTS BY LOCATION =====
  Stream<List<PostModel>> getPostsForLocation(String locationName) {
    // Returnăm un stream cu postările filtrate din cache
    return _feedController.stream.map((posts) {
      return posts.where((p) => 
        p.items.any((item) => item.locationName.toLowerCase().contains(locationName.toLowerCase()))
      ).take(10).toList();
    });
  }

  // ===== GET USER POSTS =====
  Future<List<PostModel>> getUserPosts(String userId) async {
    return await _postApi.getUserPosts(userId);
  }

  // ===== GET MY POSTS =====
  Future<List<PostModel>> getMyPosts() async {
    return await _postApi.getMyPosts();
  }

  /// Închide stream-ul când nu mai e necesar
  void dispose() {
    _feedController.close();
  }
}
