import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/post_model.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../data/repositories/user_repository.dart';
import '../../../trips/domain/repositories/trip_repository.dart';
import '../../../trips/domain/entities/activity.dart';
import '../screens/edit_post_screen.dart';
import '../screens/comments_screen.dart';

class FeedPostCard extends StatefulWidget {
  final PostModel post;

  const FeedPostCard({super.key, required this.post});

  @override
  State<FeedPostCard> createState() => _FeedPostCardState();
}

class _FeedPostCardState extends State<FeedPostCard> {
  int _currentIndex = 0;
  bool _isLiked = false;
  int _likeCount = 0;
  int _commentCount = 0;
  bool _isSaved = false;

  @override
  void initState() {
    super.initState();
    // Folosim isLiked direct din modelul postării
    _isLiked = widget.post.isLiked;

    // Setăm numărul inițial
    _likeCount = widget.post.likes;
    _commentCount = widget.post.commentsCount;
    _isSaved = widget.post.isSaved;
  }

  void _toggleLike() {
    setState(() {
      // Logică locală instantă (Optimistic UI)
      _isLiked = !_isLiked;
      if (_isLiked) {
        _likeCount++;
      } else {
        _likeCount--;
      }
    });

    // Trimitem cererea la server
    context.read<PostRepository>().likePost(widget.post.id, _isLiked);
  }

  void _openComments() async {
    final result = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (context) => CommentsScreen(
          postId: widget.post.id,
          postTitle: widget.post.mainTitle,
        ),
      ),
    );
    
    // Actualizăm numărul de comentarii dacă avem rezultat
    if (result != null && mounted) {
      setState(() {
        _commentCount = result;
      });
    }
  }

  Future<void> _toggleSave() async {
    final nextValue = !_isSaved;
    setState(() => _isSaved = nextValue);
    final success = await context.read<PostRepository>().toggleSavePost(
      widget.post.id,
      nextValue,
    );
    if (!success && mounted) {
      setState(() => _isSaved = !nextValue);
    }
  }

  Future<void> _toggleLocationSave(PostItem item, bool isLocationSaved) async {
    final tripRepository = context.read<TripRepository>();
    final locationTitle = item.locationName.trim();
    if (locationTitle.isEmpty) return;

    if (isLocationSaved) {
      await tripRepository.removeFromWishlist(locationTitle);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$locationTitle removed from wishlist')),
        );
      }
      return;
    }

    await tripRepository.addToWishlist(
      Activity(
        id: '',
        title: locationTitle,
        description: item.description,
        time: DateTime.now(),
        type: 'saved',
        latitude: item.latitude,
        longitude: item.longitude,
      ),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$locationTitle saved to wishlist')),
      );
    }
  }

  Future<void> _sharePost() async {
    final firstImage = widget.post.items.isNotEmpty
        ? widget.post.items.first.imageUrl
        : '';
    final location = widget.post.items.isNotEmpty
        ? widget.post.items.first.locationName
        : '';
    final text = [
      '${widget.post.userName} on ATLAS',
      widget.post.mainTitle,
      if (location.isNotEmpty) 'Location: $location',
      if (firstImage.isNotEmpty) firstImage,
      'Post ID: ${widget.post.id}',
    ].join('\n');
    await Share.share(text, subject: 'ATLAS post');
  }

  Future<void> _reportPost() async {
    final reasons = ['Spam', 'Harassment', 'Violence', 'False information', 'Other'];
    String selectedReason = reasons.first;
    final detailsController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Report post'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: selectedReason,
              items: reasons
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (value) {
                if (value != null) selectedReason = value;
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: detailsController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Optional details',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Report')),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<PostRepository>().reportPost(
        widget.post.id,
        reason: selectedReason,
        details: detailsController.text.trim().isEmpty ? null : detailsController.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report submitted.')),
        );
      }
    }
  }

  Future<void> _blockUser() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Block user'),
        content: Text('Block ${widget.post.userName}? You will no longer see each other.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Block')),
        ],
      ),
    );
    if (confirm == true && mounted) {
      final success = await context.read<UserRepository>().blockUser(widget.post.userId);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${widget.post.userName} was blocked')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentItem = widget.post.items.isNotEmpty
        ? widget.post.items[_currentIndex]
        : null;

    final currentUser = context.read<AuthRepository>().currentUser;
    final isMyPost = widget.post.userId == currentUser.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // HEADER
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundImage: widget.post.userPhoto.isNotEmpty
                      ? NetworkImage(widget.post.userPhoto)
                      : null,
                  child: widget.post.userPhoto.isEmpty
                      ? Text(widget.post.userName[0])
                      : null,
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.post.userName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (widget.post.items.length > 1)
                      Text(
                        widget.post.mainTitle,
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                  ],
                ),
                const Spacer(),

                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: Colors.grey),
                  onSelected: (value) {
                    if (value == 'edit') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => EditPostScreen(post: widget.post),
                        ),
                      );
                    } else if (value == 'delete') {
                      context.read<PostRepository>().deletePost(widget.post.id);
                    } else if (value == 'report') {
                      _reportPost();
                    } else if (value == 'block') {
                      _blockUser();
                    }
                  },
                  itemBuilder: (context) => [
                    if (isMyPost)
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit, size: 20),
                            SizedBox(width: 8),
                            Text("Edit"),
                          ],
                        ),
                      ),
                    if (isMyPost)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, color: Colors.red, size: 20),
                            SizedBox(width: 8),
                            Text("Delete", style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    if (!isMyPost)
                      const PopupMenuItem(
                        value: 'report',
                        child: Row(
                          children: [
                            Icon(Icons.flag_outlined, size: 20),
                            SizedBox(width: 8),
                            Text("Report"),
                          ],
                        ),
                      ),
                    if (!isMyPost)
                      const PopupMenuItem(
                        value: 'block',
                        child: Row(
                          children: [
                            Icon(Icons.block, color: Colors.red, size: 20),
                            SizedBox(width: 8),
                            Text("Block User", style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // IMAGINE (CAROUSEL)
          if (widget.post.items.isNotEmpty)
            SizedBox(
              height: 350,
              child: PageView.builder(
                itemCount: widget.post.items.length,
                onPageChanged: (index) {
                  setState(() {
                    _currentIndex = index;
                  });
                },
                itemBuilder: (context, index) {
                  return Image.network(
                    widget.post.items[index].imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (c, e, s) =>
                        Container(color: Colors.grey[200]),
                  );
                },
              ),
            ),

          // ACTION BAR
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // ❤️ LIKE BUTTON ACTIV
                    IconButton(
                      icon: Icon(
                        _isLiked ? Icons.favorite : Icons.favorite_border,
                        color: _isLiked ? Colors.red : Colors.black,
                        size: 28,
                      ),
                      onPressed: _toggleLike,
                    ),
                    Text("$_likeCount"),

                    const SizedBox(width: 8),

                    // 💬 COMMENT BUTTON
                    IconButton(
                      icon: const Icon(
                        Icons.chat_bubble_outline,
                        color: Colors.black,
                        size: 26,
                      ),
                      onPressed: _openComments,
                    ),
                    Text("$_commentCount"),

                    const SizedBox(width: 8),

                    IconButton(
                      icon: const Icon(
                        Icons.share_outlined,
                        color: Colors.black,
                        size: 26,
                      ),
                      onPressed: _sharePost,
                    ),

                    const Spacer(),

                    if (widget.post.items.length > 1)
                      Row(
                        children: List.generate(widget.post.items.length, (
                          index,
                        ) {
                          return Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _currentIndex == index
                                  ? AppColors.secondary
                                  : Colors.grey[300],
                            ),
                          );
                        }),
                      ),

                    const Spacer(),

                    IconButton(
                      icon: Icon(
                        _isSaved ? Icons.bookmark : Icons.bookmark_border,
                        size: 28,
                        color: _isSaved ? AppColors.secondary : Colors.black,
                      ),
                      onPressed: _toggleSave,
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // DESCRIERE
                if (currentItem != null) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on,
                        size: 16,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          currentItem.locationName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(currentItem.description),
                  if (currentItem.locationName.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    StreamBuilder<List<Activity>>(
                      stream: context.read<TripRepository>().getWishlist(),
                      builder: (context, snapshot) {
                        final wishlist = snapshot.data ?? [];
                        final isLocationSaved = wishlist.any(
                          (entry) =>
                              entry.title.trim().toLowerCase() ==
                              currentItem.locationName.trim().toLowerCase(),
                        );

                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _toggleLocationSave(
                            currentItem,
                            isLocationSaved,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isLocationSaved
                                      ? Icons.location_on
                                      : Icons.add_location_alt_outlined,
                                  color: isLocationSaved
                                      ? AppColors.success
                                      : AppColors.primary,
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  isLocationSaved
                                      ? 'Saved location'
                                      : 'Save location',
                                  style: TextStyle(
                                    color: isLocationSaved
                                        ? AppColors.success
                                        : AppColors.primary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
                if (widget.post.hashtags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: widget.post.hashtags
                        .map(
                          (tag) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.secondary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '#$tag',
                              style: const TextStyle(
                                color: AppColors.secondary,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
