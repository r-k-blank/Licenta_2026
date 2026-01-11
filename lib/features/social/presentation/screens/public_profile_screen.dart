import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/user_repository.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/post_model.dart';
import '../../data/models/user_model.dart';

class PublicProfileScreen extends StatefulWidget {
  final String targetUserId;

  const PublicProfileScreen({super.key, required this.targetUserId});

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  UserModel? _userProfile;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    final socialRepo = context.read<UserRepository>();
    final profile = await socialRepo.getUserProfile(widget.targetUserId);
    if (mounted) {
      setState(() {
        _userProfile = profile;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final socialRepo = context.read<UserRepository>();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Explorer Profile",
          style: TextStyle(color: AppColors.primary),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _userProfile == null
              ? const Center(child: Text("User not found"))
              : SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 30),
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: AppColors.secondary,
                        backgroundImage: _getImageProvider(_userProfile!.avatar),
                        child: _userProfile!.avatar == null
                            ? Text(_userProfile!.username[0], style: const TextStyle(fontSize: 30))
                            : null,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _userProfile!.username,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 24),

                      // --- BUTONUL DE FOLLOW / REQUEST ---
                      StreamBuilder<String>(
                        stream: socialRepo.getFollowStatus(widget.targetUserId),
                        builder: (context, statusSnapshot) {
                          final status = statusSnapshot.data ?? 'none';

                          // Configurare Buton în funcție de stare
                          String text = "Follow";
                          Color bgColor = AppColors.secondary;
                          Color textColor = Colors.white;
                          VoidCallback? onPressedAction;

                          if (status == 'following') {
                            text = "Following";
                            bgColor = Colors.grey.shade300;
                            textColor = Colors.black;
                            onPressedAction = () {
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text("Unfollow?"),
                                  content: Text("Stop seeing posts from ${_userProfile!.username}?"),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text("Cancel"),
                                    ),
                                    TextButton(
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        socialRepo.unfollowUser(widget.targetUserId);
                                      },
                                      child: const Text(
                                        "Unfollow",
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            };
                          } else if (status == 'requested') {
                            text = "Requested";
                            bgColor = Colors.grey.shade400;
                            textColor = Colors.white;
                            onPressedAction = () {
                              socialRepo.cancelFollowRequest(widget.targetUserId);
                            };
                          } else {
                            text = "Follow";
                            bgColor = AppColors.secondary;
                            textColor = Colors.white;
                            onPressedAction = () {
                              socialRepo.followUser(widget.targetUserId);
                            };
                          }

                          return ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: bgColor,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 32,
                                vertical: 12,
                              ),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            onPressed: onPressedAction,
                            child: Text(
                              text,
                              style: TextStyle(
                                color: textColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 24),

                      // --- LOGICA DE AFIȘARE POSTĂRI ---
                      StreamBuilder<String>(
                        stream: socialRepo.getFollowStatus(widget.targetUserId),
                        builder: (context, statusSnapshot) {
                          final status = statusSnapshot.data ?? 'none';

                          // 🔒 ZONA PRIVATĂ
                          if (_userProfile!.isPrivate && status != 'following') {
                            return Column(
                              children: [
                                const Divider(),
                                const SizedBox(height: 40),
                                Icon(
                                  Icons.lock_outline,
                                  size: 60,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  "This Account is Private",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const Text(
                                  "Follow to see their photos and videos.",
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ],
                            );
                          }

                          // 🔓 ZONA PUBLICĂ
                          return Column(
                            children: [
                              const Divider(),
                              _buildUserPosts(widget.targetUserId),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
    );
  }

  // GridView cu posturi din backend
  Widget _buildUserPosts(String userId) {
    final postRepo = context.read<PostRepository>();
    
    return FutureBuilder<List<PostModel>>(
      future: postRepo.getUserPosts(userId),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        final posts = snapshot.data!;
        if (posts.isEmpty)
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Text("No posts yet."),
          );

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: posts.length,
          itemBuilder: (context, index) {
            final post = posts[index];
            final img = post.items.isNotEmpty ? post.items.first.imageUrl : '';
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: Colors.grey[200],
                image: img.isNotEmpty
                    ? DecorationImage(
                        image: NetworkImage(img),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
            );
          },
        );
      },
    );
  }

  ImageProvider? _getImageProvider(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http')) return NetworkImage(url);
    try {
      return MemoryImage(base64Decode(url));
    } catch (e) {
      return null;
    }
  }
}
