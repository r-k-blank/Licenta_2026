import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/core/constants/app_colors.dart';
import 'package:my_atlas/features/social/data/models/post_model.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';
import 'package:my_atlas/features/social/presentation/widgets/feed_post_card.dart';

class SavedPostsScreen extends StatefulWidget {
  const SavedPostsScreen({super.key});

  @override
  State<SavedPostsScreen> createState() => _SavedPostsScreenState();
}

class _SavedPostsScreenState extends State<SavedPostsScreen> {
  late Future<List<PostModel>> _savedPostsFuture;

  @override
  void initState() {
    super.initState();
    _savedPostsFuture = _loadSavedPosts();
  }

  Future<List<PostModel>> _loadSavedPosts() {
    return context.read<PostRepository>().getSavedPosts();
  }

  Future<void> _refresh() async {
    setState(() {
      _savedPostsFuture = _loadSavedPosts();
    });
    await _savedPostsFuture;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Saved Posts',
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
      ),
      body: FutureBuilder<List<PostModel>>(
        future: _savedPostsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Error loading saved posts: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final posts = snapshot.data ?? [];
          if (posts.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                children: const [
                  SizedBox(height: 140),
                  Center(
                    child: Text('No saved posts yet.'),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              padding: const EdgeInsets.only(top: 10),
              itemCount: posts.length,
              itemBuilder: (context, index) {
                return FeedPostCard(post: posts[index]);
              },
            ),
          );
        },
      ),
    );
  }
}
