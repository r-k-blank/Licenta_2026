import '../../../../core/services/api_service.dart';
import '../models/comment_model.dart';

/// Service pentru interacțiunea cu API-ul de comentarii
class CommentApiService {
  final ApiService _api = ApiService();

  // ===== CREATE COMMENT =====
  Future<CommentModel?> createComment({
    required String postId,
    required String content,
    String? parentId,
  }) async {
    try {
      final response = await _api.post('/comments', data: {
        'postId': postId,
        'content': content,
        if (parentId != null) 'parentId': parentId,
      });

      if (response.data != null) {
        return CommentModel.fromJson(response.data);
      }
      return null;
    } catch (e) {
      print('❌ [CommentApi] Error creating comment: $e');
      return null;
    }
  }

  // ===== GET POST COMMENTS =====
  Future<CommentsResponse> getPostComments(
    String postId, {
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _api.get(
        '/comments/post/$postId',
        queryParameters: {
          'page': page.toString(),
          'limit': limit.toString(),
        },
      );

      if (response.data != null) {
        return CommentsResponse.fromJson(response.data);
      }
      return CommentsResponse(comments: [], total: 0, page: 1, totalPages: 1);
    } catch (e) {
      print('❌ [CommentApi] Error getting comments: $e');
      return CommentsResponse(comments: [], total: 0, page: 1, totalPages: 1);
    }
  }

  // ===== GET COMMENT REPLIES =====
  Future<CommentsResponse> getCommentReplies(
    String commentId, {
    int page = 1,
    int limit = 10,
  }) async {
    try {
      final response = await _api.get(
        '/comments/$commentId/replies',
        queryParameters: {
          'page': page.toString(),
          'limit': limit.toString(),
        },
      );

      if (response.data != null) {
        // Replies response uses 'replies' instead of 'comments'
        final data = response.data;
        return CommentsResponse(
          comments: (data['replies'] as List? ?? [])
              .map((c) => CommentModel.fromJson(c as Map<String, dynamic>))
              .toList(),
          total: data['total'] ?? 0,
          page: data['page'] ?? 1,
          totalPages: data['totalPages'] ?? 1,
        );
      }
      return CommentsResponse(comments: [], total: 0, page: 1, totalPages: 1);
    } catch (e) {
      print('❌ [CommentApi] Error getting replies: $e');
      return CommentsResponse(comments: [], total: 0, page: 1, totalPages: 1);
    }
  }

  // ===== UPDATE COMMENT =====
  Future<CommentModel?> updateComment(String commentId, String content) async {
    try {
      final response = await _api.put('/comments/$commentId', data: {
        'content': content,
      });

      if (response.data != null) {
        return CommentModel.fromJson(response.data);
      }
      return null;
    } catch (e) {
      print('❌ [CommentApi] Error updating comment: $e');
      return null;
    }
  }

  // ===== DELETE COMMENT =====
  Future<bool> deleteComment(String commentId) async {
    try {
      final response = await _api.delete('/comments/$commentId');
      return response.data?['success'] == true;
    } catch (e) {
      print('❌ [CommentApi] Error deleting comment: $e');
      return false;
    }
  }

  // ===== LIKE COMMENT =====
  Future<bool> likeComment(String commentId) async {
    try {
      final response = await _api.post('/comments/$commentId/like');
      return response.data?['liked'] == true;
    } catch (e) {
      print('❌ [CommentApi] Error liking comment: $e');
      return false;
    }
  }

  // ===== UNLIKE COMMENT =====
  Future<bool> unlikeComment(String commentId) async {
    try {
      final response = await _api.delete('/comments/$commentId/like');
      return response.data?['liked'] == false;
    } catch (e) {
      print('❌ [CommentApi] Error unliking comment: $e');
      return false;
    }
  }
}
