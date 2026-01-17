import 'package:flutter/material.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../../../core/constants/app_colors.dart';
import '../../data/models/comment_model.dart';
import '../../data/datasources/comment_api_service.dart';

/// Screen pentru afișarea comentariilor unui post
class CommentsScreen extends StatefulWidget {
  final String postId;
  final String postTitle;

  const CommentsScreen({
    super.key,
    required this.postId,
    required this.postTitle,
  });

  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  final CommentApiService _commentApi = CommentApiService();
  final TextEditingController _commentController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<CommentModel> _comments = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isSending = false;
  int _currentPage = 1;
  bool _hasMore = false;
  String? _replyingToId;
  String? _replyingToName;

  @override
  void initState() {
    super.initState();
    _loadComments();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _commentController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMoreComments();
    }
  }

  Future<void> _loadComments() async {
    setState(() {
      _isLoading = true;
      _currentPage = 1;
    });

    final response = await _commentApi.getPostComments(widget.postId);

    setState(() {
      _comments = response.comments;
      _hasMore = response.hasMore;
      _isLoading = false;
    });
  }

  Future<void> _loadMoreComments() async {
    if (_isLoadingMore || !_hasMore) return;

    setState(() => _isLoadingMore = true);

    final response = await _commentApi.getPostComments(
      widget.postId,
      page: _currentPage + 1,
    );

    setState(() {
      _comments.addAll(response.comments);
      _currentPage++;
      _hasMore = response.hasMore;
      _isLoadingMore = false;
    });
  }

  Future<void> _sendComment() async {
    final content = _commentController.text.trim();
    if (content.isEmpty || _isSending) return;

    setState(() => _isSending = true);

    final comment = await _commentApi.createComment(
      postId: widget.postId,
      content: content,
      parentId: _replyingToId,
    );

    if (comment != null) {
      setState(() {
        if (_replyingToId != null) {
          // Add reply to parent comment
          final parentIndex = _comments.indexWhere((c) => c.id == _replyingToId);
          if (parentIndex != -1) {
            final parent = _comments[parentIndex];
            _comments[parentIndex] = parent.copyWith(
              replies: [...parent.replies, comment],
              repliesCount: parent.repliesCount + 1,
            );
          }
        } else {
          // Add top-level comment
          _comments.insert(0, comment);
        }
        _commentController.clear();
        _replyingToId = null;
        _replyingToName = null;
      });
    }

    setState(() => _isSending = false);
  }

  void _startReply(String commentId, String userName) {
    setState(() {
      _replyingToId = commentId;
      _replyingToName = userName;
    });
    FocusScope.of(context).requestFocus(FocusNode());
    Future.delayed(const Duration(milliseconds: 100), () {
      FocusScope.of(context).requestFocus(FocusNode());
    });
  }

  void _cancelReply() {
    setState(() {
      _replyingToId = null;
      _replyingToName = null;
    });
  }

  Future<void> _toggleLike(CommentModel comment) async {
    final index = _comments.indexWhere((c) => c.id == comment.id);
    if (index == -1) return;

    // Optimistic update
    setState(() {
      _comments[index] = comment.copyWith(
        isLiked: !comment.isLiked,
        likesCount: comment.isLiked
            ? comment.likesCount - 1
            : comment.likesCount + 1,
      );
    });

    // API call
    if (comment.isLiked) {
      await _commentApi.unlikeComment(comment.id);
    } else {
      await _commentApi.likeComment(comment.id);
    }
  }

  Future<void> _deleteComment(CommentModel comment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Comment'),
        content: const Text('Are you sure you want to delete this comment?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final success = await _commentApi.deleteComment(comment.id);
    if (success) {
      setState(() {
        _comments.removeWhere((c) => c.id == comment.id);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // Prevenim pop-ul automat
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          // Facem pop manual cu rezultatul
          Navigator.of(context).pop(_comments.length);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Comments'),
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(_comments.length),
          ),
        ),
        body: Column(
          children: [
            // Post title header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: Colors.grey.shade200),
                ),
              ),
              child: Text(
                widget.postTitle,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            // Comments list
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _comments.isEmpty
                      ? _buildEmptyState()
                      : RefreshIndicator(
                          onRefresh: _loadComments,
                          child: ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(16),
                            itemCount: _comments.length + (_isLoadingMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == _comments.length) {
                                return const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(16),
                                    child: CircularProgressIndicator(),
                                  ),
                                );
                            }
                            return _CommentWidget(
                              comment: _comments[index],
                              onReply: _startReply,
                              onLike: _toggleLike,
                              onDelete: _deleteComment,
                            );
                          },
                        ),
                      ),
          ),

          // Reply indicator
          if (_replyingToId != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.grey.shade100,
              child: Row(
                children: [
                  Text(
                    'Replying to @$_replyingToName',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _cancelReply,
                    child: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
            ),

          // Comment input
          Container(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 8,
              bottom: MediaQuery.of(context).padding.bottom + 8,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentController,
                    decoration: InputDecoration(
                      hintText: _replyingToId != null
                          ? 'Write a reply...'
                          : 'Write a comment...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                    maxLines: 3,
                    minLines: 1,
                  ),
                ),
                const SizedBox(width: 8),
                _isSending
                    ? const SizedBox(
                        width: 40,
                        height: 40,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        onPressed: _sendComment,
                        icon: const Icon(Icons.send),
                        color: AppColors.primary,
                      ),
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'No comments yet',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Be the first to comment!',
            style: TextStyle(
              color: Colors.grey.shade400,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

/// Widget pentru un singur comentariu
class _CommentWidget extends StatelessWidget {
  final CommentModel comment;
  final Function(String id, String userName) onReply;
  final Function(CommentModel) onLike;
  final Function(CommentModel) onDelete;

  const _CommentWidget({
    required this.comment,
    required this.onReply,
    required this.onLike,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Main comment
        _buildCommentTile(context, comment, isReply: false),

        // Replies
        if (comment.replies.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 48),
            child: Column(
              children: comment.replies
                  .map((reply) => _buildCommentTile(context, reply, isReply: true))
                  .toList(),
            ),
          ),

        // Show more replies
        if (comment.repliesCount > comment.replies.length)
          Padding(
            padding: const EdgeInsets.only(left: 48, top: 8),
            child: GestureDetector(
              onTap: () {
                // TODO: Load more replies
              },
              child: Text(
                'View ${comment.repliesCount - comment.replies.length} more replies',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),

        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildCommentTile(BuildContext context, CommentModel c, {required bool isReply}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isReply ? 8 : 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: isReply ? 14 : 18,
            backgroundImage:
                c.userAvatar.isNotEmpty ? NetworkImage(c.userAvatar) : null,
            child: c.userAvatar.isEmpty
                ? Text(c.userName[0], style: TextStyle(fontSize: isReply ? 10 : 12))
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      c.userName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      timeago.format(c.createdAt),
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  c.content,
                  style: const TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => onLike(c),
                      child: Row(
                        children: [
                          Icon(
                            c.isLiked ? Icons.favorite : Icons.favorite_border,
                            size: 16,
                            color: c.isLiked ? Colors.red : Colors.grey,
                          ),
                          if (c.likesCount > 0) ...[
                            const SizedBox(width: 4),
                            Text(
                              '${c.likesCount}',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    GestureDetector(
                      onTap: () => onReply(
                        comment.id, // Always reply to parent
                        c.userName,
                      ),
                      child: Text(
                        'Reply',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (c.isOwn) ...[
                      const SizedBox(width: 16),
                      GestureDetector(
                        onTap: () => onDelete(c),
                        child: Text(
                          'Delete',
                          style: TextStyle(
                            color: Colors.red.shade400,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
