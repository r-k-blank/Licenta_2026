import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/post_model.dart';
import '../widgets/feed_post_card.dart';

class UserPostsFeedScreen extends StatefulWidget {
  final List<DocumentSnapshot> posts; // Lista de documente din Firebase
  final int initialIndex;             // Poziția pe care ai dat click (0, 1, 2...)
  final String userName;              // Numele userului (pentru AppBar)

  const UserPostsFeedScreen({
    super.key,
    required this.posts,
    required this.initialIndex,
    required this.userName,
  });

  @override
  State<UserPostsFeedScreen> createState() => _UserPostsFeedScreenState();
}

class _UserPostsFeedScreenState extends State<UserPostsFeedScreen> {
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    // ESTIMARE POZIȚIE: 
    // O postare are cam 500 pixeli înălțime (350 poză + 100 header/footer + margini).
    // Setăm scroll-ul inițial la: index * 500.
    // Nu e pixel-perfect, dar te duce în zona corectă instant.
    double initialOffset = widget.initialIndex * 520.0;
    _scrollController = ScrollController(initialScrollOffset: initialOffset);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "${widget.userName}'s Posts",
          style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        // Săgeata înapoi apare automat ('automaticallyImplyLeading: true' e default)
        iconTheme: const IconThemeData(color: AppColors.primary),
      ),
      body: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.only(top: 10),
        itemCount: widget.posts.length,
        itemBuilder: (context, index) {
          final doc = widget.posts[index];
          // Convertim documentul în PostModel
          final post = PostModel.fromSnapshot(doc);
          
          return FeedPostCard(post: post);
        },
      ),
    );
  }
}