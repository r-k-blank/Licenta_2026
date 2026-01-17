import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/api_service.dart';
import '../../data/models/chat_models.dart';
import '../bloc/chat_bloc.dart';
import '../bloc/chat_event.dart';
import 'chat_screen.dart';

/// Ecran pentru căutarea utilizatorilor și inițierea unei conversații noi
class SearchUsersScreen extends StatefulWidget {
  const SearchUsersScreen({super.key});

  @override
  State<SearchUsersScreen> createState() => _SearchUsersScreenState();
}

class _SearchUsersScreenState extends State<SearchUsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ApiService _api = ApiService();
  
  List<UserSearchResult> _users = [];
  List<UserSearchResult> _followers = [];
  bool _isLoading = false;
  bool _isLoadingFollowers = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadFollowers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFollowers() async {
    try {
      // Încarcă lista de followeri (utilizatorii cu care poți vorbi)
      final response = await _api.get('/users/followers');
      
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        setState(() {
          _followers = data.map((u) => UserSearchResult.fromJson(u)).toList();
          _isLoadingFollowers = false;
        });
      }
    } catch (e) {
      print('❌ [SearchUsers] Error loading followers: $e');
      setState(() => _isLoadingFollowers = false);
    }
  }

  Future<void> _searchUsers(String query) async {
    if (query.isEmpty) {
      setState(() {
        _users = [];
        _searchQuery = '';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _searchQuery = query;
    });

    try {
      final response = await _api.get('/users/search', queryParameters: {
        'q': query,
      });
      
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        setState(() {
          _users = data.map((u) => UserSearchResult.fromJson(u)).toList();
        });
      }
    } catch (e) {
      print('❌ [SearchUsers] Error searching: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _startConversation(UserSearchResult user) async {
    // Verifică dacă poți trimite mesaje acestui utilizator
    try {
      final response = await _api.get('/chat/can-message/${user.id}');
      
      if (response.statusCode == 200 && response.data['canMessage'] == true) {
        // Creează sau găsește conversația existentă
        final createResponse = await _api.post('/chat/conversations/with/${user.id}');
        
        if (createResponse.statusCode == 200 || createResponse.statusCode == 201) {
          final conversationId = createResponse.data['id'];
          
          // Creează ChatUserModel pentru celălalt utilizator
          final otherUser = ChatUserModel(
            id: user.id,
            username: user.username,
            avatar: user.avatar,
          );
          
          // Notifică BLoC să reîncarce conversațiile
          if (mounted) {
            context.read<ChatBloc>().add(LoadConversations());
          }
          
          // Navighează la ecranul de chat
          if (mounted) {
            Navigator.pushReplacement(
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
                response.data['reason'] ?? 'Cannot message this user. You need to follow each other.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      print('❌ [SearchUsers] Error starting conversation: $e');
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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('New Message'),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search users...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _searchUsers('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey.shade100,
              ),
              onChanged: (value) {
                if (value.length >= 2) {
                  _searchUsers(value);
                } else if (value.isEmpty) {
                  _searchUsers('');
                }
              },
            ),
          ),

          // Results
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _searchQuery.isNotEmpty
                    ? _buildSearchResults()
                    : _buildFollowersList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults() {
    if (_users.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No users found for "$_searchQuery"',
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _users.length,
      itemBuilder: (context, index) {
        final user = _users[index];
        return _UserTile(
          user: user,
          onTap: () => _startConversation(user),
        );
      },
    );
  }

  Widget _buildFollowersList() {
    if (_isLoadingFollowers) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_followers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No mutual followers yet',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You can only message users who follow you',
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'Suggested',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _followers.length,
            itemBuilder: (context, index) {
              final user = _followers[index];
              return _UserTile(
                user: user,
                onTap: () => _startConversation(user),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Widget pentru afișarea unui utilizator în listă
class _UserTile extends StatelessWidget {
  final UserSearchResult user;
  final VoidCallback onTap;

  const _UserTile({
    required this.user,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        radius: 24,
        backgroundImage: user.avatar != null && user.avatar!.isNotEmpty
            ? NetworkImage(user.avatar!)
            : null,
        child: user.avatar == null || user.avatar!.isEmpty
            ? Text(
                user.username.isNotEmpty ? user.username[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 18),
              )
            : null,
      ),
      title: Text(
        user.username,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: user.fullName != null && user.fullName!.isNotEmpty
          ? Text(
              user.fullName!,
              style: TextStyle(color: Colors.grey.shade600),
            )
          : null,
      trailing: const Icon(Icons.chat_bubble_outline, color: AppColors.primary),
    );
  }
}

/// Model pentru rezultatele căutării
class UserSearchResult {
  final String id;
  final String username;
  final String? fullName;
  final String? avatar;

  UserSearchResult({
    required this.id,
    required this.username,
    this.fullName,
    this.avatar,
  });

  factory UserSearchResult.fromJson(Map<String, dynamic> json) {
    return UserSearchResult(
      id: json['id'] ?? '',
      username: json['username'] ?? 'Unknown',
      fullName: json['fullName'] ?? json['name'],
      avatar: json['avatar'],
    );
  }
}
