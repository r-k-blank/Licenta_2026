import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/post_model.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../screens/edit_post_screen.dart';
import '../screens/comments_screen.dart';
import '../../../../features/trips/domain/repositories/trip_repository.dart';
import '../../../../features/trips/domain/entities/activity.dart';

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

  @override
  void initState() {
    super.initState();
    // Folosim isLiked direct din modelul postării
    _isLiked = widget.post.isLiked;

    // Setăm numărul inițial
    _likeCount = widget.post.likes;
    _commentCount = widget.post.commentsCount;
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

  @override
  Widget build(BuildContext context) {
    final currentItem = widget.post.items.isNotEmpty
        ? widget.post.items[_currentIndex]
        : null;

    final tripRepo = context.read<TripRepository>();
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

                // MENIU OPȚIUNI (Edit/Delete)
                if (isMyPost)
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, color: Colors.grey),
                    onSelected: (value) {
                      if (value == 'edit') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                EditPostScreen(post: widget.post),
                          ),
                        );
                      } else if (value == 'delete') {
                        context.read<PostRepository>().deletePost(
                          widget.post.id,
                        );
                      }
                    },
                    itemBuilder: (context) => [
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
                    ],
                  )
                else if (widget.post.items.length > 1)
                  const Icon(Icons.photo_library, color: Colors.grey),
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

                    // WISHLIST BUTTON
                    if (currentItem != null)
                      StreamBuilder<List<Activity>>(
                        stream: tripRepo.getWishlist(),
                        builder: (context, snapshot) {
                          final wishlist = snapshot.data ?? [];
                          final isSaved = wishlist.any(
                            (act) => act.title == currentItem.locationName,
                          );

                          return IconButton(
                            icon: Icon(
                              isSaved ? Icons.bookmark : Icons.bookmark_border,
                              size: 28,
                              color: isSaved
                                  ? AppColors.secondary
                                  : Colors.black,
                            ),
                            onPressed: () {
                              if (isSaved) {
                                (tripRepo as dynamic).removeFromWishlist(
                                  currentItem.locationName,
                                );
                              } else {
                                final activity = Activity(
                                  id: '',
                                  title: currentItem.locationName,
                                  time: DateTime.now(),
                                  type: 'saved',
                                  latitude: currentItem.latitude,
                                  longitude: currentItem.longitude,
                                );
                                tripRepo.addToWishlist(activity);
                              }
                            },
                          );
                        },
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
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
