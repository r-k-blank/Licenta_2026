import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/repositories/social_repository.dart';

class PublicProfileScreen extends StatelessWidget {
  final String targetUserId;

  const PublicProfileScreen({super.key, required this.targetUserId});

  @override
  Widget build(BuildContext context) {
    final socialRepo = context.read<SocialRepository>();

    return Scaffold(
      appBar: AppBar(title: const Text("Explorer Profile")),
      body: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance.collection('users').doc(targetUserId).get(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          final data = snapshot.data!.data() as Map<String, dynamic>?;
          if (data == null) return const Center(child: Text("User not found"));

          final name = data['name'] ?? 'Unknown';
          final photoUrl = data['photoUrl'];

          return SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 30),
                CircleAvatar(
                  radius: 50,
                  backgroundColor: AppColors.secondary,
                  backgroundImage: _getImageProvider(photoUrl),
                  child: photoUrl == null ? Text(name[0], style: const TextStyle(fontSize: 30)) : null,
                ),
                const SizedBox(height: 16),
                Text(name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                
                const SizedBox(height: 24),

                // --- BUTONUL DE FOLLOW ---
                StreamBuilder<bool>(
                  stream: socialRepo.isFollowing(targetUserId),
                  builder: (context, followSnapshot) {
                    final isFollowing = followSnapshot.data ?? false;

                    return ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isFollowing ? Colors.grey : AppColors.secondary,
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                      ),
                      onPressed: () {
                        if (isFollowing) {
                          socialRepo.unfollowUser(targetUserId);
                        } else {
                          socialRepo.followUser(targetUserId);
                        }
                      },
                      child: Text(
                        isFollowing ? "Unfollow" : "Follow",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    );
                  },
                ),
                
                const SizedBox(height: 24),
                // Aici ai putea afișa și excursiile lui publice în viitor
                const Divider(),
                const Text("Public Trips will appear here."),
              ],
            ),
          );
        },
      ),
    );
  }

  ImageProvider? _getImageProvider(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http')) return NetworkImage(url);
    try { return MemoryImage(base64Decode(url)); } catch (e) { return null; }
  }
}