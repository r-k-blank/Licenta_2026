import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/user_repository.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';
import 'package:my_atlas/features/chat/presentation/screens/chat_screen.dart';
import 'package:my_atlas/features/chat/presentation/bloc/chat_bloc.dart';
import 'package:my_atlas/features/chat/presentation/bloc/chat_event.dart';
import 'package:my_atlas/features/chat/data/models/chat_models.dart';
import 'package:my_atlas/core/services/api_service.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/post_model.dart';
import '../../data/models/user_model.dart';
import 'user_posts_feed_screen.dart';

class PublicProfileScreen extends StatefulWidget {
  final String targetUserId;

  const PublicProfileScreen({super.key, required this.targetUserId});

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  UserModel? _userProfile;
  bool _isLoading = true;
  final ApiService _api = ApiService();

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

  Future<void> _startConversation() async {
    if (_userProfile == null) return;
    
    try {
      // Verifică dacă poate trimite mesaje
      final checkResponse = await _api.get('/chat/can-message/${widget.targetUserId}');
      
      if (checkResponse.statusCode == 200 && checkResponse.data['canMessage'] == true) {
        // Creează sau găsește conversația existentă
        final createResponse = await _api.post('/chat/conversations/with/${widget.targetUserId}');
        
        if (createResponse.statusCode == 200 || createResponse.statusCode == 201) {
          final conversationId = createResponse.data['id'];
          
          // Creează ChatUserModel pentru celălalt utilizator
          final otherUser = ChatUserModel(
            id: widget.targetUserId,
            username: _userProfile!.username,
            avatar: _userProfile!.avatar,
          );
          
          // Notifică BLoC să reîncarce conversațiile
          if (mounted) {
            context.read<ChatBloc>().add(LoadConversations());
          }
          
          // Navighează la ecranul de chat
          if (mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ChatScreen(
                  conversationId: conversationId,
                  otherUser: otherUser,
                ),
              ),
            );
          }
        }
      } else {
        // Nu poate trimite mesaje - afișează mesaj
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                checkResponse.data['reason'] ?? 'Cannot message this user. You need to follow each other.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      print('❌ [PublicProfile] Error starting conversation: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error starting conversation'),
            backgroundColor: Colors.red,
          ),
        );
      }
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
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'block') {
                await socialRepo.blockUser(widget.targetUserId);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('User blocked')),
                  );
                  Navigator.pop(context);
                }
              } else if (value == 'unblock') {
                await socialRepo.unblockUser(widget.targetUserId);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('User unblocked')),
                  );
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'block',
                child: Text('Block user'),
              ),
              PopupMenuItem(
                value: 'unblock',
                child: Text('Unblock user'),
              ),
            ],
          ),
        ],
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

                      // --- BUTOANE FOLLOW / MESSAGE ---
                      StreamBuilder<String>(
                        stream: socialRepo.getFollowStatus(widget.targetUserId),
                        builder: (context, statusSnapshot) {
                          final status = statusSnapshot.data ?? 'none';

                          // Configurare Buton Follow în funcție de stare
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
                          } else if (status == 'blocked') {
                            text = "Blocked";
                            bgColor = Colors.red.shade100;
                            textColor = Colors.red.shade800;
                            onPressedAction = null;
                          } else {
                            text = "Follow";
                            bgColor = AppColors.secondary;
                            textColor = Colors.white;
                            onPressedAction = () {
                              socialRepo.followUser(widget.targetUserId);
                            };
                          }

                          return Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // Follow Button
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: bgColor,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 28,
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
                              ),
                              const SizedBox(width: 12),
                              // Message Button
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 12,
                                  ),
                                  side: const BorderSide(color: AppColors.primary),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                                onPressed: status == 'blocked' ? null : () => _startConversation(),
                                icon: const Icon(
                                  Icons.message_outlined,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                                label: const Text(
                                  'Message',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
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
                          if (status == 'blocked') {
                            return Column(
                              children: [
                                const Divider(),
                                const SizedBox(height: 40),
                                Icon(
                                  Icons.block,
                                  size: 60,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  "Blocked profile",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            );
                          }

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
            return GestureDetector(
              onTap: () {
                // Navigăm la ecranul de Feed cu toate postările utilizatorului
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => UserPostsFeedScreen(
                      posts: posts,
                      initialIndex: index,
                      userName: _userProfile?.username ?? 'User',
                    ),
                  ),
                );
              },
              child: Container(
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
