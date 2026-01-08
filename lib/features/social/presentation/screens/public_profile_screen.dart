import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/user_repository.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/post_model.dart'; // Pt PostModel

class PublicProfileScreen extends StatelessWidget {
  final String targetUserId;

  const PublicProfileScreen({super.key, required this.targetUserId});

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
      body: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance
            .collection('users')
            .doc(targetUserId)
            .get(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());

          final data = snapshot.data!.data() as Map<String, dynamic>?;
          if (data == null) return const Center(child: Text("User not found"));

          final name = data['name'] ?? 'Unknown';
          final photoUrl = data['photoUrl'];
          final isPrivate = data['isPrivate'] ?? false; // 👈 Verificăm setarea

          return SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 30),
                CircleAvatar(
                  radius: 50,
                  backgroundColor: AppColors.secondary,
                  backgroundImage: _getImageProvider(photoUrl),
                  child: photoUrl == null
                      ? Text(name[0], style: const TextStyle(fontSize: 30))
                      : null,
                ),
                const SizedBox(height: 16),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),

                // --- BUTONUL DE FOLLOW / REQUEST ---
                StreamBuilder<String>(
                  stream: socialRepo.getFollowStatus(targetUserId),
                  builder: (context, statusSnapshot) {
                    final status = statusSnapshot.data ?? 'none';

                    // Configurare Buton în funcție de stare
                    String text = "Follow";
                    Color bgColor = AppColors.secondary;
                    Color textColor = Colors.white;
                    VoidCallback? onPressedAction;

                    if (status == 'following') {
                      // CAZ 1: Îl urmărești deja
                      text = "Following";
                      bgColor = Colors.grey.shade300;
                      textColor = Colors.black;
                      onPressedAction = () {
                        // Confirmare Unfollow
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text("Unfollow?"),
                            content: Text("Stop seeing posts from $name?"),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text("Cancel"),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  socialRepo.unfollowUser(targetUserId);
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
                      // CAZ 2: Ai trimis cerere (AȘA CUM AI CERUT)
                      text = "Requested";
                      bgColor = Colors.grey.shade400; // Gri, ca să pară inactiv
                      textColor = Colors.white;
                      onPressedAction = () {
                        // Logică: Dacă apeși pe "Requested", anulezi cererea
                        socialRepo.cancelFollowRequest(targetUserId);
                      };
                    } else {
                      // CAZ 3: Nu îl urmărești (Follow)
                      text = "Follow";
                      bgColor = AppColors.secondary;
                      textColor = Colors.white;
                      onPressedAction = () {
                        socialRepo.followUser(targetUserId);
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
                  stream: socialRepo.getFollowStatus(targetUserId),
                  builder: (context, statusSnapshot) {
                    final status = statusSnapshot.data ?? 'none';

                    // 🔒 ZONA PRIVATĂ
                    // Dacă e Privat ȘI NU îl urmăresc -> Arată Lacăt
                    if (isPrivate && status != 'following') {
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

                    // 🔓 ZONA PUBLICĂ (Sau e Private dar sunt Follower)
                    return Column(
                      children: [
                        const Divider(),
                        // Aici pui GridView-ul cu postări (copiat din ProfileScreen sau o componentă reutilizabilă)
                        _buildUserPosts(targetUserId),
                      ],
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // GridView identic cu cel din Profil
  Widget _buildUserPosts(String userId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('posts')
          .where('userId', isEqualTo: userId)
          .orderBy('timestamp', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs;
        if (docs.isEmpty)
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
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final post = PostModel.fromSnapshot(docs[index]);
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
