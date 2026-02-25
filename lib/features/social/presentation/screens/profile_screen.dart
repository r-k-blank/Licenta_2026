import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/settings/settings_screen.dart';
import 'package:my_atlas/features/trips/presentation/screens/trip_history_screen.dart';
import 'package:my_atlas/features/social/data/repositories/user_repository.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../features/auth/domain/repositories/auth_repository.dart';
import '../../../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../../../features/auth/presentation/bloc/auth_event.dart';
import '../../data/models/post_model.dart';
import '../../../auth/presentation/screens/edit_profile_screen.dart';
import 'user_posts_feed_screen.dart';
import 'followers_list_screen.dart';
import 'saved_posts_screen.dart';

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
          IconButton(
            icon: const Icon(Icons.settings, color: AppColors.primary),
            onPressed: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.red),
            onPressed: () {
              context.read<AuthBloc>().add(AuthLogoutPressed());
            },
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          // Luăm datele direct din authUser (care vine din backend)
          final String? photoData = authUser.photoUrl;
          final String displayName = authUser.name;
          final String displayEmail = authUser.email;
          // TODO: visitedCountries ar trebui să vină din profil
          final List<dynamic> visitedCountries = [];
          final int countriesCount = visitedCountries.length;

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
                          '?',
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

                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text("Edit Profile"),
                      onPressed: () {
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
                    OutlinedButton.icon(
                      icon: const Icon(Icons.history, size: 18),
                      label: const Text("Trip History"),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const TripHistoryScreen(),
                          ),
                        );
                      },
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.bookmark, size: 18),
                      label: const Text("Saved"),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SavedPostsScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // --- STATISTICI ---
                Builder(
                  builder: (context) {
                    final socialRepo = context.read<UserRepository>();
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildStatColumn(
                          '$countriesCount',
                          'Countries',
                        ), // Placeholder
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.grey.shade300,
                        ),

                        // FOLLOWERS - clickable
                        StreamBuilder<int>(
                          stream: socialRepo.getFollowersCount(authUser.id),
                          initialData: 0,
                          builder: (context, s) => GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => FollowersListScreen(
                                    userId: authUser.id,
                                    listType: FollowListType.followers,
                                    username: displayName,
                                  ),
                                ),
                              );
                            },
                            child: _buildStatColumn('${s.data}', 'Followers'),
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.grey.shade300,
                        ),

                        // FOLLOWING - clickable
                        StreamBuilder<int>(
                          stream: socialRepo.getFollowingCount(authUser.id),
                          initialData: 0,
                          builder: (context, s) => GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => FollowersListScreen(
                                    userId: authUser.id,
                                    listType: FollowListType.following,
                                    username: displayName,
                                  ),
                                ),
                              );
                            },
                            child: _buildStatColumn('${s.data}', 'Following'),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                if (visitedCountries.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Wrap(
                      spacing: 8,
                      children: visitedCountries.map((country) {
                        return Chip(
                          label: Text(country.toString()),
                          backgroundColor: AppColors.secondary.withOpacity(0.1),
                          labelStyle: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "My Adventures",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 👇 GRID VIEW CU POSTS DIN BACKEND
                Builder(
                  builder: (context) {
                    final postRepo = context.read<PostRepository>();
                    return FutureBuilder<List<PostModel>>(
                      future: postRepo.getMyPosts(),
                      builder: (context, snapshot) {
                        // 1. Verificăm Erorile
                        if (snapshot.hasError) {
                          print("Eroare Grid: ${snapshot.error}");
                          return Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Text(
                              "Error loading posts: ${snapshot.error}",
                              style: TextStyle(color: Colors.red[800]),
                              textAlign: TextAlign.center,
                            ),
                          );
                        }

                        // 2. Loading
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        final posts = snapshot.data ?? [];
                        if (posts.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.all(20.0),
                            child: Text(
                              "No adventures yet. Create your first post!",
                            ),
                          );
                        }

                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: 1,
                              ),
                          itemCount: posts.length,
                          itemBuilder: (context, index) {
                            try {
                              final post = posts[index];
                              final imageUrl = post.items.isNotEmpty
                                  ? post.items.first.imageUrl
                                  : '';

                              return GestureDetector(
                                onTap: () {
                                  // Navigăm la ecranul de Feed cu toate postările
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => UserPostsFeedScreen(
                                        posts: posts, // Trimitem toată lista
                                        initialIndex: index,
                                        userName: displayName,
                                      ),
                                    ),
                                  );
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    color: Colors.grey[200],
                                    image: imageUrl.isNotEmpty
                                        ? DecorationImage(
                                            image: NetworkImage(imageUrl),
                                            fit: BoxFit.cover,
                                          )
                                        : null,
                                  ),
                                ),
                              );
                            } catch (e) {
                              return Container(color: Colors.red.withOpacity(0.1));
                            }
                          },
                        );
                      },
                    );
                  },
                ),

                const SizedBox(height: 40),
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
