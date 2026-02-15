import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/push_notification_service.dart';
import '../../data/models/chat_models.dart';
import '../bloc/chat_bloc.dart';
import '../bloc/chat_event.dart';
import '../bloc/chat_state.dart';

/// Ecran de chat pentru o conversație
class ChatScreen extends StatefulWidget {
  final String conversationId;
  final ChatUserModel otherUser;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.otherUser,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  StreamSubscription? _messageSubscription;

  @override
  void initState() {
    super.initState();
    // Setează conversația activă pentru a nu primi notificări
    PushNotificationService().setActiveConversation(widget.conversationId);
    
    context.read<ChatBloc>().add(LoadMessages(widget.conversationId));
    _scrollController.addListener(_onScroll);
    
    // Ascultă mesajele noi în timp real
    _listenToNewMessages();
  }
  
  void _listenToNewMessages() {
    _messageSubscription = PushNotificationService().messageStream.listen((data) {
      final conversationId = data['conversationId'] as String?;
      
      print('💬 [ChatScreen] Received message for conversation: $conversationId (current: ${widget.conversationId})');
      
      // Verifică dacă mesajul e pentru această conversație
      if (conversationId == widget.conversationId) {
        print('💬 [ChatScreen] Message data: $data');
        
        // Crează MessageModel din datele primite
        final message = MessageModel(
          id: data['id'] ?? DateTime.now().toIso8601String(),
          content: data['content'] ?? '',
          type: _parseMessageType(data['type']),
          senderId: data['senderId'] ?? '',
          senderName: data['senderName'] ?? '',
          senderAvatar: data['senderAvatar'],
          isOwn: data['isOwn'] ?? false,
          isRead: data['isRead'] ?? false,
          imageUrl: data['imageUrl'],
          latitude: data['latitude']?.toDouble(),
          longitude: data['longitude']?.toDouble(),
          locationName: data['locationName'],
          createdAt: data['createdAt'] != null 
              ? DateTime.parse(data['createdAt']) 
              : DateTime.now(),
        );
        
        print('💬 [ChatScreen] Adding message: ${message.content} (isOwn: ${message.isOwn})');
        
        // Adaugă mesajul în chat
        if (mounted) {
          context.read<ChatBloc>().add(NewMessageReceived(
            message: message,
            conversationId: widget.conversationId,
          ));
          
          // Scroll la ultimul mesaj
          _scrollToBottom();
        }
      }
    });
  }
  
  MessageType _parseMessageType(String? type) {
    switch (type) {
      case 'image':
        return MessageType.image;
      case 'location':
        return MessageType.location;
      default:
        return MessageType.text;
    }
  }
  
  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    // Resetează conversația activă când ieșim din chat
    PushNotificationService().setActiveConversation(null);
    
    _messageSubscription?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels <=
        _scrollController.position.minScrollExtent + 200) {
      context.read<ChatBloc>().add(LoadMoreMessages(widget.conversationId));
    }
  }

  void _sendMessage() {
    final content = _messageController.text.trim();
    if (content.isEmpty) return;

    context.read<ChatBloc>().add(SendMessage(
          conversationId: widget.conversationId,
          content: content,
        ));

    _messageController.clear();
    _scrollToBottom();
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundImage: widget.otherUser.avatar != null
                  ? NetworkImage(widget.otherUser.avatar!)
                  : null,
              child: widget.otherUser.avatar == null
                  ? Text(widget.otherUser.username[0].toUpperCase())
                  : null,
            ),
            const SizedBox(width: 12),
            Text(
              widget.otherUser.username,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'profile') {
                // Navigate to profile
              } else if (value == 'delete') {
                _confirmDeleteConversation();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: [
                    Icon(Icons.person_outline, size: 20),
                    SizedBox(width: 12),
                    Text('View Profile'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, size: 20, color: Colors.red),
                    SizedBox(width: 12),
                    Text('Delete Chat', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: BlocBuilder<ChatBloc, ChatState>(
        builder: (context, state) {
          if (state is MessagesLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is MessagesError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  Text(state.message),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context
                        .read<ChatBloc>()
                        .add(LoadMessages(widget.conversationId)),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          if (state is MessagesLoaded) {
            return Column(
              children: [
                // Messages list
                Expanded(
                  child: state.messages.isEmpty
                      ? _buildEmptyState()
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: state.messages.length,
                          itemBuilder: (context, index) {
                            final message = state.messages[index];
                            final previousMessage =
                                index > 0 ? state.messages[index - 1] : null;
                            final showDate = _shouldShowDate(
                              message,
                              previousMessage,
                            );

                            return Column(
                              children: [
                                if (showDate)
                                  _DateSeparator(date: message.createdAt),
                                _MessageBubble(
                                  message: message,
                                  onDelete: () => _deleteMessage(message.id),
                                ),
                              ],
                            );
                          },
                        ),
                ),

                // Input area
                _MessageInput(
                  controller: _messageController,
                  focusNode: _focusNode,
                  onSend: _sendMessage,
                  isSending: state.isSending,
                ),
              ],
            );
          }

          return const SizedBox();
        },
      ),
    );
  }

  bool _shouldShowDate(MessageModel current, MessageModel? previous) {
    if (previous == null) return true;

    final currentDate = DateTime(
      current.createdAt.year,
      current.createdAt.month,
      current.createdAt.day,
    );
    final previousDate = DateTime(
      previous.createdAt.year,
      previous.createdAt.month,
      previous.createdAt.day,
    );

    return currentDate.isAfter(previousDate);
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            'Start the conversation!',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Say hi to ${widget.otherUser.username}',
            style: TextStyle(
              color: Colors.grey.shade400,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  void _deleteMessage(String messageId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Message'),
        content: const Text('Are you sure you want to delete this message?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      context.read<ChatBloc>().add(DeleteMessage(
            messageId: messageId,
            conversationId: widget.conversationId,
          ));
    }
  }

  void _confirmDeleteConversation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Conversation'),
        content: const Text(
          'Are you sure you want to delete this entire conversation? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      context.read<ChatBloc>().add(DeleteConversation(widget.conversationId));
      Navigator.pop(context);
    }
  }
}

/// Separator pentru date între mesaje
class _DateSeparator extends StatelessWidget {
  final DateTime date;

  const _DateSeparator({required this.date});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          Expanded(child: Divider(color: Colors.grey.shade300)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              _formatDate(date),
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(child: Divider(color: Colors.grey.shade300)),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final messageDate = DateTime(date.year, date.month, date.day);

    if (messageDate == today) {
      return 'Today';
    } else if (messageDate == yesterday) {
      return 'Yesterday';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }
}

/// Bubble pentru un mesaj
class _MessageBubble extends StatelessWidget {
  final MessageModel message;
  final VoidCallback onDelete;

  const _MessageBubble({
    required this.message,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isOwn = message.isOwn;

    return GestureDetector(
      onLongPress: isOwn ? onDelete : null,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          mainAxisAlignment:
              isOwn ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!isOwn) ...[
              CircleAvatar(
                radius: 14,
                backgroundImage: message.senderAvatar.isNotEmpty
                    ? NetworkImage(message.senderAvatar)
                    : null,
                child: message.senderAvatar.isEmpty
                    ? Text(message.senderName[0], style: const TextStyle(fontSize: 10))
                    : null,
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isOwn ? AppColors.primary : Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isOwn ? 18 : 4),
                    bottomRight: Radius.circular(isOwn ? 4 : 18),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment:
                      isOwn ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    // Content based on type
                    if (message.type == MessageType.image && message.imageUrl != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          message.imageUrl!,
                          width: 200,
                          fit: BoxFit.cover,
                        ),
                      )
                    else if (message.type == MessageType.location)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.location_on,
                            size: 16,
                            color: isOwn ? Colors.white70 : Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            message.locationName ?? 'Location',
                            style: TextStyle(
                              color: isOwn ? Colors.white : Colors.black87,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        message.content,
                        style: TextStyle(
                          color: isOwn ? Colors.white : Colors.black87,
                          fontSize: 15,
                        ),
                      ),

                    const SizedBox(height: 4),

                    // Time and read status
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatTime(message.createdAt),
                          style: TextStyle(
                            color: isOwn ? Colors.white60 : Colors.grey,
                            fontSize: 11,
                          ),
                        ),
                        if (isOwn) ...[
                          const SizedBox(width: 4),
                          Icon(
                            message.isRead ? Icons.done_all : Icons.done,
                            size: 14,
                            color: message.isRead ? Colors.blue.shade200 : Colors.white60,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (isOwn) const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}

/// Input pentru mesaje
class _MessageInput extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;
  final bool isSending;

  const _MessageInput({
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.isSending,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 8,
        top: 8,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Attachment button
          IconButton(
            icon: Icon(Icons.add_circle_outline, color: Colors.grey.shade600),
            onPressed: () {
              // Show attachment options (image, location)
            },
          ),

          // Text input
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              decoration: InputDecoration(
                hintText: 'Type a message...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey.shade100,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
              ),
              maxLines: 4,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => onSend(),
            ),
          ),

          const SizedBox(width: 8),

          // Send button
          isSending
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : IconButton(
                  icon: const Icon(Icons.send),
                  color: AppColors.primary,
                  onPressed: onSend,
                ),
        ],
      ),
    );
  }
}
