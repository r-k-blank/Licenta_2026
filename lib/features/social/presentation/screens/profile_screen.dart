import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/auth/presentation/bloc/edit_profile_screen.dart';
import 'package:my_atlas/features/social/data/repositories/social_repository.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../features/auth/domain/repositories/auth_repository.dart';
import '../../../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../../../features/auth/presentation/bloc/auth_event.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authUser = context.read<AuthRepository>().currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Profile',
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          // BUTONUL DE IESIRE (LOGOUT)
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.red),
            onPressed: () {
              context.read<AuthBloc>().add(AuthLogoutPressed());
            },
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(authUser.id)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!.data() as Map<String, dynamic>?;
          final String? photoData = data?['photoUrl'] ?? authUser.photoUrl;
          final String displayName = data?['name'] ?? authUser.name;
          final String displayEmail = authUser.email;

          return SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 20),
                // --- AVATAR ---
                CircleAvatar(
                  radius: 60,
                  backgroundColor: AppColors.secondary,
                  backgroundImage: _getImageProvider(photoData),
                  child: photoData == null
                      ? const Text(
                          'JD',
                          style: TextStyle(fontSize: 32, color: Colors.white),
                        )
                      : null,
                ),
                const SizedBox(height: 16),

                // --- NUME ---
                Text(
                  displayName,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  displayEmail,
                  style: const TextStyle(fontSize: 16, color: Colors.grey),
                ),

                const SizedBox(height: 16),

                // 👇 BUTON EDIT PROFILE (Pus aici sub nume, e mai vizibil)
                OutlinedButton.icon(
                  icon: const Icon(Icons.edit, size: 18),
                  label: const Text("Edit Profile"),
                  onPressed: () {
                    // TRIMITERE DATE CĂTRE SETTINGS
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => EditProfileScreen(
                          currentName: displayName,
                          currentPhotoData: photoData,
                        ),
                      ),
                    );
                  },
                ),

                // ... restul statisticilor ...
                const SizedBox(height: 24),
                Builder(
                  // Folosim Builder pentru a avea un context curat sub MultiRepositoryProvider
                  builder: (context) {
                    final socialRepo = context.read<SocialRepository>();

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Țări (Momentan Hardcoded sau legat de Trips)
                        _buildStatColumn('12', 'Countries'),
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.grey.shade300,
                        ),

                        // Locuri (Momentan Hardcoded)
                        _buildStatColumn('45', 'Places'),
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.grey.shade300,
                        ),

                        // 👇 FOLLOWERS REAL (Folosim StreamBuilder)
                        StreamBuilder<int>(
                          stream: socialRepo.getFollowersCount(authUser.id),
                          initialData: 0,
                          builder: (context, snapshot) {
                            return _buildStatColumn(
                              snapshot.data.toString(),
                              'Followers',
                            );
                          },
                        ),

                        // Poți adăuga și Following dacă vrei
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.grey.shade300,
                        ),
                        StreamBuilder<int>(
                          stream: socialRepo.getFollowingCount(authUser.id),
                          initialData: 0,
                          builder: (context, snapshot) {
                            return _buildStatColumn(
                              snapshot.data.toString(),
                              'Following',
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
                // ...
              ],
            ),
          );
        },
      ),
    );
  }

  // ... restul metodelor helper (_getImageProvider, _buildStatColumn) ...
  ImageProvider? _getImageProvider(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http')) return NetworkImage(url);
    try {
      return MemoryImage(base64Decode(url));
    } catch (e) {
      return null;
    }
  }

  Widget _buildStatColumn(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 14, color: Colors.grey)),
      ],
    );
  }
}
