import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/core/constants/app_colors.dart';
import 'package:my_atlas/features/social/data/datasources/user_api_service.dart';
import 'package:my_atlas/features/social/data/repositories/user_repository.dart';
import 'package:my_atlas/features/social/presentation/screens/public_profile_screen.dart';
import 'package:my_atlas/features/auth/domain/repositories/auth_repository.dart';

enum FollowListType { followers, following }

class FollowersListScreen extends StatefulWidget {
  final String userId;
  final FollowListType listType;
  final String username;

  const FollowersListScreen({
    super.key,
    required this.userId,
    required this.listType,
    required this.username,
  });

  @override
  State<FollowersListScreen> createState() => _FollowersListScreenState();
}

class _FollowersListScreenState extends State<FollowersListScreen> {
  List<UserListItem> _users = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    final userRepo = context.read<UserRepository>();
    
    try {
      final users = widget.listType == FollowListType.followers
          ? await userRepo.getFollowers(widget.userId)
          : await userRepo.getFollowing(widget.userId);
      
      if (mounted) {
        setState(() {
          _users = users;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('❌ [FollowersList] Error loading users: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.listType == FollowListType.followers 
        ? 'Followers' 
        : 'Following';
    
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.username,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            Text(
              title,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _users.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        widget.listType == FollowListType.followers
                            ? Icons.people_outline
                            : Icons.person_add_disabled,
                        size: 60,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        widget.listType == FollowListType.followers
                            ? 'No followers yet'
                            : 'Not following anyone',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadUsers,
                  child: ListView.builder(
                    itemCount: _users.length,
                    itemBuilder: (context, index) {
                      final user = _users[index];
                      return _buildUserTile(user);
                    },
                  ),
                ),
    );
  }

  Widget _buildUserTile(UserListItem user) {
    final currentUserId = context.read<AuthRepository>().currentUser.id;
    final isOwnProfile = user.id == currentUserId;
    
    return ListTile(
      leading: CircleAvatar(
        radius: 25,
        backgroundColor: AppColors.secondary.withOpacity(0.2),
        backgroundImage: _getImageProvider(user.avatar),
        child: user.avatar == null
            ? Text(
                user.username.isNotEmpty ? user.username[0].toUpperCase() : '?',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              )
            : null,
      ),
      title: Text(
        user.username,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        '${user.postsCount} posts',
        style: TextStyle(
          color: Colors.grey[600],
          fontSize: 12,
        ),
      ),
      trailing: isOwnProfile
          ? null // Nu afișăm nimic pentru propriul profil
          : _buildFollowButton(user),
      onTap: () {
        if (isOwnProfile) {
          // Nu navigăm la propriul profil public
          return;
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PublicProfileScreen(
              targetUserId: user.id,
            ),
          ),
        );
      },
    );
  }

  Widget _buildFollowButton(UserListItem user) {
    final userRepo = context.read<UserRepository>();
    
    return StreamBuilder<String>(
      stream: userRepo.getFollowStatus(user.id),
      builder: (context, snapshot) {
        final status = snapshot.data ?? (user.isFollowing ? 'following' : 'none');
        
        if (status == 'following') {
          return OutlinedButton(
            onPressed: () => _showUnfollowDialog(user, userRepo),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              side: BorderSide(color: Colors.grey[300]!),
            ),
            child: const Text(
              'Following',
              style: TextStyle(color: Colors.black87),
            ),
          );
        } else if (status == 'requested') {
          return OutlinedButton(
            onPressed: () {
              userRepo.cancelFollowRequest(user.id);
            },
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              side: BorderSide(color: Colors.grey[400]!),
              backgroundColor: Colors.grey[200],
            ),
            child: const Text(
              'Requested',
              style: TextStyle(color: Colors.black54),
            ),
          );
        } else {
          return ElevatedButton(
            onPressed: () {
              userRepo.followUser(user.id);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.secondary,
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            child: const Text(
              'Follow',
              style: TextStyle(color: Colors.white),
            ),
          );
        }
      },
    );
  }

  void _showUnfollowDialog(UserListItem user, UserRepository userRepo) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unfollow?'),
        content: Text('Stop following ${user.username}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              userRepo.unfollowUser(user.id);
            },
            child: const Text(
              'Unfollow',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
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
