import '../../../../core/services/api_service.dart';
import '../models/user_model.dart';

/// Service pentru interacțiunea cu API-ul de users
class UserApiService {
  final ApiService _api = ApiService();

  // ===== GET CURRENT USER =====
  Future<UserModel?> getCurrentUser() async {
    try {
      final response = await _api.get('/users/me');
      final data = response.data;
      if (data != null && data['id'] != null) {
        return UserModel.fromJson(data);
      }
      return null;
    } catch (e) {
      print('❌ [UserApi] Error getting current user: $e');
      return null;
    }
  }

  // ===== GET USER BY ID =====
  Future<UserModel?> getUserById(String userId) async {
    try {
      final response = await _api.get('/users/$userId');
      final data = response.data;
      if (data != null && data['id'] != null) {
        return UserModel.fromJson(data);
      }
      return null;
    } catch (e) {
      print('❌ [UserApi] Error getting user $userId: $e');
      return null;
    }
  }

  // ===== UPDATE PROFILE =====
  Future<UserModel?> updateProfile({
    String? username,
    String? bio,
    String? avatar,
    bool? isPrivate,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (username != null) body['username'] = username;
      if (bio != null) body['bio'] = bio;
      if (avatar != null) body['avatar'] = avatar;
      if (isPrivate != null) body['isPrivate'] = isPrivate;

      final response = await _api.patch('/users/me', data: body);
      final data = response.data;
      if (data != null && data['id'] != null) {
        return UserModel.fromJson(data);
      }
      return null;
    } catch (e) {
      print('❌ [UserApi] Error updating profile: $e');
      return null;
    }
  }

  // ===== SEARCH USERS =====
  Future<List<UserSearchResult>> searchUsers(String query, {int limit = 20}) async {
    try {
      final response = await _api.get('/users/search', queryParameters: {
        'q': query,
        'limit': limit.toString(),
      });
      final data = response.data;
      
      if (data is List) {
        return data.map((u) => UserSearchResult.fromJson(u)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [UserApi] Error searching users: $e');
      return [];
    }
  }

  // ===== FOLLOW USER =====
  Future<FollowResult?> followUser(String userId) async {
    try {
      final response = await _api.post('/users/$userId/follow');
      final data = response.data;
      if (data != null && data['success'] == true) {
        return FollowResult(
          success: true,
          status: data['status'] ?? 'active',
        );
      }
      return FollowResult(success: false, status: null);
    } catch (e) {
      print('❌ [UserApi] Error following user: $e');
      return null;
    }
  }

  // ===== UNFOLLOW USER =====
  Future<bool> unfollowUser(String userId) async {
    try {
      final response = await _api.delete('/users/$userId/follow');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [UserApi] Error unfollowing user: $e');
      return false;
    }
  }

  // ===== CHECK IF FOLLOWING =====
  Future<FollowStatus> isFollowing(String userId) async {
    try {
      final response = await _api.get('/users/$userId/is-following');
      final data = response.data;
      return FollowStatus(
        isFollowing: data?['isFollowing'] ?? false,
        status: data?['status'],
      );
    } catch (e) {
      print('❌ [UserApi] Error checking follow status: $e');
      return FollowStatus(isFollowing: false, status: null);
    }
  }

  // ===== GET FOLLOWERS =====
  Future<List<UserListItem>> getFollowers(String userId) async {
    try {
      final response = await _api.get('/users/$userId/followers');
      final data = response.data;
      if (data is List) {
        return data.map((u) => UserListItem.fromJson(u)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [UserApi] Error getting followers: $e');
      return [];
    }
  }

  // ===== GET FOLLOWING =====
  Future<List<UserListItem>> getFollowing(String userId) async {
    try {
      final response = await _api.get('/users/$userId/following');
      final data = response.data;
      if (data is List) {
        return data.map((u) => UserListItem.fromJson(u)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [UserApi] Error getting following: $e');
      return [];
    }
  }

  // ===== GET PENDING REQUESTS =====
  Future<List<FollowRequest>> getPendingRequests() async {
    try {
      final response = await _api.get('/users/me/requests');
      final data = response.data;
      if (data is List) {
        return data.map((r) => FollowRequest.fromJson(r)).toList();
      }
      return [];
    } catch (e) {
      print('❌ [UserApi] Error getting pending requests: $e');
      return [];
    }
  }

  // ===== ACCEPT FOLLOW REQUEST =====
  Future<bool> acceptFollowRequest(String requesterId) async {
    try {
      final response = await _api.post('/users/me/requests/$requesterId/accept');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [UserApi] Error accepting follow request: $e');
      return false;
    }
  }

  // ===== REJECT FOLLOW REQUEST =====
  Future<bool> rejectFollowRequest(String requesterId) async {
    try {
      final response = await _api.delete('/users/me/requests/$requesterId');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [UserApi] Error rejecting follow request: $e');
      return false;
    }
  }

  // ===== BLOCK USER =====
  Future<bool> blockUser(String userId) async {
    try {
      final response = await _api.post('/users/$userId/block');
      return response.data?['blocked'] == true;
    } catch (e) {
      print('❌ [UserApi] Error blocking user: $e');
      return false;
    }
  }

  // ===== UNBLOCK USER =====
  Future<bool> unblockUser(String userId) async {
    try {
      final response = await _api.delete('/users/$userId/block');
      return response.data?['blocked'] == false;
    } catch (e) {
      print('❌ [UserApi] Error unblocking user: $e');
      return false;
    }
  }
}

// ===== HELPER CLASSES =====

class UserSearchResult {
  final String id;
  final String username;
  final String? email;
  final String? avatar;
  final String? bio;
  final int postsCount;
  final int followersCount;
  final bool isFollowing;
  final String? followStatus;

  UserSearchResult({
    required this.id,
    required this.username,
    this.email,
    this.avatar,
    this.bio,
    this.postsCount = 0,
    this.followersCount = 0,
    this.isFollowing = false,
    this.followStatus,
  });

  factory UserSearchResult.fromJson(Map<String, dynamic> json) {
    return UserSearchResult(
      id: json['id'],
      username: json['username'] ?? '',
      email: json['email'],
      avatar: json['avatar'],
      bio: json['bio'],
      postsCount: json['postsCount'] ?? 0,
      followersCount: json['followersCount'] ?? 0,
      isFollowing: json['isFollowing'] ?? false,
      followStatus: json['followStatus'],
    );
  }
}

class UserListItem {
  final String id;
  final String username;
  final String? avatar;
  final int postsCount;
  final bool isFollowing;

  UserListItem({
    required this.id,
    required this.username,
    this.avatar,
    this.postsCount = 0,
    this.isFollowing = false,
  });

  factory UserListItem.fromJson(Map<String, dynamic> json) {
    return UserListItem(
      id: json['id'],
      username: json['username'] ?? '',
      avatar: json['avatar'],
      postsCount: json['postsCount'] ?? 0,
      isFollowing: json['isFollowing'] ?? false,
    );
  }
}

class FollowResult {
  final bool success;
  final String? status; // 'active' or 'pending'

  FollowResult({required this.success, this.status});
}

class FollowStatus {
  final bool isFollowing;
  final String? status;

  FollowStatus({required this.isFollowing, this.status});
}

class FollowRequest {
  final String id;
  final String username;
  final String? avatar;
  final int postsCount;
  final DateTime requestedAt;

  FollowRequest({
    required this.id,
    required this.username,
    this.avatar,
    this.postsCount = 0,
    required this.requestedAt,
  });

  factory FollowRequest.fromJson(Map<String, dynamic> json) {
    return FollowRequest(
      id: json['id'],
      username: json['username'] ?? '',
      avatar: json['avatar'],
      postsCount: json['postsCount'] ?? 0,
      requestedAt: DateTime.parse(json['requestedAt']),
    );
  }
}
