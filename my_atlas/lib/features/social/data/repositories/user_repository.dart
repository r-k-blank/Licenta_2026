import 'dart:async';
import '../datasources/user_api_service.dart';
import '../models/user_model.dart';
import '../../../auth/domain/entities/auth_user.dart';

/// Repository pentru gestionarea utilizatorilor
/// Folosește backend-ul NestJS în loc de Firebase
class UserRepository {
  final UserApiService _userApi = UserApiService();

  // Cache pentru status-uri follow
  final Map<String, String> _followStatusCache = {};
  final Map<String, int> _followersCountCache = {};
  final Map<String, int> _followingCountCache = {};
  
  // Stream controllers pentru follow status
  final Map<String, StreamController<String>> _followStatusControllers = {};

  UserRepository();
  
  // Get or create controller for a user's follow status
  StreamController<String> _getFollowStatusController(String userId) {
    if (!_followStatusControllers.containsKey(userId)) {
      _followStatusControllers[userId] = StreamController<String>.broadcast();
    }
    return _followStatusControllers[userId]!;
  }

  // ===== SEARCH =====
  Future<List<AuthUser>> searchUsers(String query) async {
    if (query.isEmpty) return [];
    
    final results = await _userApi.searchUsers(query);
    
    return results.map((r) => AuthUser(
      id: r.id,
      name: r.username,
      email: r.email ?? '',
      photoUrl: r.avatar,
    )).toList();
  }

  // ===== GET USER PROFILE =====
  Future<UserModel?> getUserProfile(String userId) async {
    return await _userApi.getUserById(userId);
  }

  // ===== GET CURRENT USER =====
  Future<UserModel?> getCurrentUser() async {
    return await _userApi.getCurrentUser();
  }

  // ===== FOLLOW USER =====
  Future<void> followUser(String targetUserId) async {
    final result = await _userApi.followUser(targetUserId);
    if (result != null && result.success) {
      final newStatus = result.status == 'pending' ? 'requested' : 'following';
      _followStatusCache[targetUserId] = newStatus;
      // Notificăm stream-ul
      _getFollowStatusController(targetUserId).add(newStatus);
      // Incrementăm count-ul
      _followersCountCache[targetUserId] = (_followersCountCache[targetUserId] ?? 0) + 1;
    }
  }

  // ===== UNFOLLOW USER =====
  Future<void> unfollowUser(String targetUserId) async {
    final success = await _userApi.unfollowUser(targetUserId);
    if (success) {
      _followStatusCache[targetUserId] = 'none';
      // Notificăm stream-ul
      _getFollowStatusController(targetUserId).add('none');
      // Decrementăm count-ul
      if (_followersCountCache.containsKey(targetUserId)) {
        _followersCountCache[targetUserId] = (_followersCountCache[targetUserId]! - 1).clamp(0, double.maxFinite.toInt());
      }
    }
  }

  // ===== GET FOLLOW STATUS (Stream pentru compatibilitate) =====
  Stream<String> getFollowStatus(String targetUserId) async* {
    // Emit cached value first if exists
    if (_followStatusCache.containsKey(targetUserId)) {
      yield _followStatusCache[targetUserId]!;
    }
    
    // Then fetch fresh data
    final status = await _userApi.isFollowing(targetUserId);
    String statusString;
    if (status.isFollowing) {
      statusString = 'following';
    } else if (status.status == 'pending') {
      statusString = 'requested';
    } else {
      statusString = 'none';
    }
    
    _followStatusCache[targetUserId] = statusString;
    yield statusString;
    
    // Listen to further changes from the controller
    await for (final newStatus in _getFollowStatusController(targetUserId).stream) {
      yield newStatus;
    }
  }

  // ===== GET FOLLOWERS COUNT (Stream pentru compatibilitate) =====
  Stream<int> getFollowersCount(String userId) async* {
    // Emit cached value first
    if (_followersCountCache.containsKey(userId)) {
      yield _followersCountCache[userId]!;
    }
    
    // Fetch fresh data
    final user = await _userApi.getUserById(userId);
    if (user != null) {
      _followersCountCache[userId] = user.followersCount;
      yield user.followersCount;
    } else {
      yield 0;
    }
  }

  // ===== GET FOLLOWING COUNT (Stream pentru compatibilitate) =====
  Stream<int> getFollowingCount(String userId) async* {
    // Emit cached value first
    if (_followingCountCache.containsKey(userId)) {
      yield _followingCountCache[userId]!;
    }
    
    // Fetch fresh data
    final user = await _userApi.getUserById(userId);
    if (user != null) {
      _followingCountCache[userId] = user.followingCount;
      yield user.followingCount;
    } else {
      yield 0;
    }
  }

  // ===== CANCEL FOLLOW REQUEST =====
  Future<void> cancelFollowRequest(String targetUserId) async {
    await _userApi.unfollowUser(targetUserId);
    _followStatusCache[targetUserId] = 'none';
    // Notificăm stream-ul
    _getFollowStatusController(targetUserId).add('none');
  }

  // ===== GET FOLLOWERS LIST =====
  Future<List<UserListItem>> getFollowers(String userId) async {
    return await _userApi.getFollowers(userId);
  }

  // ===== GET FOLLOWING LIST =====
  Future<List<UserListItem>> getFollowing(String userId) async {
    return await _userApi.getFollowing(userId);
  }

  // ===== GET PENDING REQUESTS =====
  Future<List<FollowRequest>> getPendingRequests() async {
    return await _userApi.getPendingRequests();
  }

  // ===== ACCEPT REQUEST =====
  Future<bool> acceptFollowRequest(String requesterId) async {
    return await _userApi.acceptFollowRequest(requesterId);
  }

  // ===== REJECT REQUEST =====
  Future<bool> rejectFollowRequest(String requesterId) async {
    return await _userApi.rejectFollowRequest(requesterId);
  }

  // ===== UPDATE PROFILE =====
  Future<UserModel?> updateProfile({
    String? username,
    String? bio,
    String? avatar,
    bool? isPrivate,
  }) async {
    return await _userApi.updateProfile(
      username: username,
      bio: bio,
      avatar: avatar,
      isPrivate: isPrivate,
    );
  }

  /// Invalidează cache-ul pentru un user
  void invalidateCache(String userId) {
    _followStatusCache.remove(userId);
    _followersCountCache.remove(userId);
    _followingCountCache.remove(userId);
  }

  /// Curăță tot cache-ul
  void clearCache() {
    _followStatusCache.clear();
    _followersCountCache.clear();
    _followingCountCache.clear();
  }

  // ===== BLOCK USER =====
  Future<bool> blockUser(String targetUserId) async {
    final success = await _userApi.blockUser(targetUserId);
    if (success) {
      _followStatusCache[targetUserId] = 'blocked';
      _getFollowStatusController(targetUserId).add('blocked');
    }
    return success;
  }

  // ===== UNBLOCK USER =====
  Future<bool> unblockUser(String targetUserId) async {
    final success = await _userApi.unblockUser(targetUserId);
    if (success) {
      _followStatusCache[targetUserId] = 'none';
      _getFollowStatusController(targetUserId).add('none');
    }
    return success;
  }
}
