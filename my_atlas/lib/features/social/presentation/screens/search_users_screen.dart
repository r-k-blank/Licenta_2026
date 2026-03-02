import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/user_repository.dart';
import '../../../../core/constants/app_colors.dart';
import '../bloc/search_bloc.dart';
import 'public_profile_screen.dart'; // Vom crea asta la pasul urmator

class SearchUsersScreen extends StatelessWidget {
  const SearchUsersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SearchBloc(
        userRepository: context.read<UserRepository>(),
      ),
      child: const _SearchView(),
    );
  }
}

class _SearchView extends StatelessWidget {
  const _SearchView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          style: const TextStyle(color: Colors.black),
          decoration: const InputDecoration(
            hintText: 'Search explorers...',
            border: InputBorder.none,
            hintStyle: TextStyle(color: Colors.grey),
          ),
          onChanged: (value) {
            // Trimitem evenimentul la fiecare tastă apăsată
            context.read<SearchBloc>().add(SearchQueryChanged(value));
          },
        ),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: BlocBuilder<SearchBloc, SearchState>(
        builder: (context, state) {
          if (state is SearchLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          
          if (state is SearchError) {
            return Center(child: Text(state.message));
          }

          if (state is SearchLoaded) {
            if (state.users.isEmpty) {
              return const Center(child: Text("No explorers found."));
            }

            return ListView.builder(
              itemCount: state.users.length,
              itemBuilder: (context, index) {
                final user = state.users[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundImage: _getImageProvider(user.photoUrl),
                    backgroundColor: AppColors.secondary,
                    child: user.photoUrl == null ? Text(user.name[0]) : null,
                  ),
                  title: Text(user.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(user.email), // Sau poți ascunde emailul
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () {
                    // Navigăm la profilul public al userului găsit
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PublicProfileScreen(targetUserId: user.id),
                      ),
                    );
                  },
                );
              },
            );
          }

          return const Center(child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search, size: 64, color: Colors.grey),
              Text("Start typing to find friends"),
            ],
          ));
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