import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/push_notification_service.dart';
import '../../../../core/services/upload_api_service.dart';
import '../../data/datasources/chat_api_service.dart';
import '../../data/models/chat_models.dart';
import '../bloc/chat_bloc.dart';
import '../bloc/chat_event.dart';
import '../bloc/chat_state.dart';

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
  final _messageController = TextEditingController();
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  final _chatApi = ChatApiService();
  final _audioRecorder = AudioRecorder();
  final _audioPlayer = AudioPlayer();

  StreamSubscription? _messageSub;
  StreamSubscription? _updatedSub;
  StreamSubscription? _deletedSub;
  StreamSubscription? _readSub;
  Timer? _recordTimer;

  bool _searchMode = false;
  bool _isRecording = false;
  bool _didInitialScroll = false;
  int _recordSeconds = 0;
  DateTime? _recordStart;
  String? _playingAudioUrl;

  @override
  void initState() {
    super.initState();
    PushNotificationService().setActiveConversation(widget.conversationId);
    context.read<ChatBloc>().add(LoadMessages(widget.conversationId));
    _scrollController.addListener(_onScroll);
    _audioPlayer.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() => _playingAudioUrl = null);
    });
    _bindRealtime();
  }

  @override
  void dispose() {
    PushNotificationService().setActiveConversation(null);
    _messageSub?.cancel();
    _updatedSub?.cancel();
    _deletedSub?.cancel();
    _readSub?.cancel();
    _recordTimer?.cancel();
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    _messageController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _bindRealtime() {
    final push = PushNotificationService();

    _messageSub = push.messageStream.listen((data) {
      if (data['conversationId'] != widget.conversationId || !mounted) return;
      context.read<ChatBloc>().add(
            NewMessageReceived(
              message: MessageModel.fromJson(data),
              conversationId: widget.conversationId,
            ),
          );
      _scrollToBottom();
    });

    _updatedSub = push.messageUpdatedStream.listen((data) {
      if (data['conversationId'] != widget.conversationId || !mounted) return;
      final messageJson = data['message'];
      if (messageJson is! Map<String, dynamic>) return;
      context.read<ChatBloc>().add(
            MessageUpdatedReceived(
              message: MessageModel.fromJson(messageJson),
              conversationId: widget.conversationId,
            ),
          );
    });

    _deletedSub = push.messageDeletedStream.listen((data) {
      if (data['conversationId'] != widget.conversationId || !mounted) return;
      final messageId = data['messageId'] as String?;
      if (messageId == null) return;
      context.read<ChatBloc>().add(
            MessageDeletedReceived(
              messageId: messageId,
              conversationId: widget.conversationId,
            ),
          );
    });

    _readSub = push.messageReadStream.listen((data) {
      if (data['conversationId'] != widget.conversationId || !mounted) return;
      final readerId = data['readerId'] as String?;
      final readAt = DateTime.tryParse((data['readAt'] ?? '').toString());
      if (readerId == null || readAt == null) return;
      context.read<ChatBloc>().add(
            MessageReadReceiptReceived(
              conversationId: widget.conversationId,
              readerId: readerId,
              readAt: readAt,
            ),
          );
    });
  }

  void _onScroll() {
    if (_scrollController.position.pixels <=
        _scrollController.position.minScrollExtent + 200) {
      context.read<ChatBloc>().add(LoadMoreMessages(widget.conversationId));
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    Future.delayed(const Duration(milliseconds: 100), () {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  void _jumpToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
  }

  void _sendText() {
    final content = _messageController.text.trim();
    if (content.isEmpty) return;
    context.read<ChatBloc>().add(
          SendMessage(conversationId: widget.conversationId, content: content),
        );
    _messageController.clear();
    _scrollToBottom();
  }

  Future<void> _toggleRecord() async {
    if (_isRecording) {
      await _stopRecord();
    } else {
      await _startRecord();
    }
  }

  Future<void> _startRecord() async {
    if (!await _audioRecorder.hasPermission()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Microphone permission required')),
      );
      return;
    }

    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _audioRecorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);

    setState(() {
      _isRecording = true;
      _recordSeconds = 0;
      _recordStart = DateTime.now();
    });
    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _recordSeconds++);
    });
  }

  Future<void> _stopRecord() async {
    final path = await _audioRecorder.stop();
    _recordTimer?.cancel();
    setState(() => _isRecording = false);
    if (path == null) return;

    final durationMs = _recordStart == null
        ? 0
        : DateTime.now().difference(_recordStart!).inMilliseconds;
    if (durationMs < 500) return;

    final audioUrl = await uploadApiService.uploadImage(
      File(path),
      folder: 'chat_audio',
    );
    if (audioUrl == null || !mounted) return;

    context.read<ChatBloc>().add(
          SendMessage(
            conversationId: widget.conversationId,
            content: 'Voice message',
            type: MessageType.voice,
            audioUrl: audioUrl,
            durationMs: durationMs,
          ),
        );
    _scrollToBottom();
  }

  Future<void> _handleLongPress(MessageModel message) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message.isOwn && message.type == MessageType.text)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit'),
                onTap: () => Navigator.pop(context, 'edit'),
              ),
            ListTile(
              leading: const Icon(Icons.forward_outlined),
              title: const Text('Forward'),
              onTap: () => Navigator.pop(context, 'forward'),
            ),
            if (message.isOwn)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Delete', style: TextStyle(color: Colors.red)),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
          ],
        ),
      ),
    );

    if (action == 'edit') {
      _editMessage(message);
    } else if (action == 'forward') {
      _forwardMessage(message);
    } else if (action == 'delete') {
      _deleteMessage(message.id);
    }
  }

  Future<void> _editMessage(MessageModel message) async {
    final controller = TextEditingController(text: message.content);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit message'),
        content: TextField(controller: controller, maxLines: 4),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (value == null || value.isEmpty || !mounted) return;
    context.read<ChatBloc>().add(
          EditMessage(
            messageId: message.id,
            conversationId: widget.conversationId,
            content: value,
          ),
        );
  }

  Future<void> _forwardMessage(MessageModel message) async {
    final conversations = await _chatApi.getConversations();
    if (!mounted) return;
    final target = await showDialog<ConversationModel>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Forward to'),
        content: SizedBox(
          width: double.maxFinite,
          height: 320,
          child: ListView.builder(
            itemCount: conversations.length,
            itemBuilder: (context, index) {
              final c = conversations[index];
              return ListTile(
                title: Text(c.displayName),
                subtitle: Text(
                  c.lastMessagePreview ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.pop(context, c),
              );
            },
          ),
        ),
      ),
    );
    if (target == null || !mounted) return;
    context.read<ChatBloc>().add(
          ForwardMessage(
            messageId: message.id,
            sourceConversationId: widget.conversationId,
            targetConversationId: target.id,
          ),
        );
  }

  Future<void> _deleteMessage(String messageId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete message'),
        content: const Text('Are you sure?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      context.read<ChatBloc>().add(
            DeleteMessage(
              messageId: messageId,
              conversationId: widget.conversationId,
            ),
          );
    }
  }

  Future<void> _openAudio(String? url) async {
    if (url == null) return;
    try {
      if (_playingAudioUrl == url) {
        await _audioPlayer.stop();
        if (!mounted) return;
        setState(() => _playingAudioUrl = null);
        return;
      }

      await _audioPlayer.stop();
      await _audioPlayer.play(UrlSource(url));
      if (!mounted) return;
      setState(() => _playingAudioUrl = url);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nu pot reda mesajul vocal')),
      );
    }
  }

  void _showSeenByDetails(MessageModel message) {
    if (message.seenBy.isEmpty) return;
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: message.seenBy.length,
          itemBuilder: (context, index) {
            final seen = message.seenBy[index];
            final seenAt = seen.seenAt;
            final timeText = seenAt == null
                ? '-'
                : '${seenAt.day.toString().padLeft(2, '0')}/${seenAt.month.toString().padLeft(2, '0')} ${seenAt.hour.toString().padLeft(2, '0')}:${seenAt.minute.toString().padLeft(2, '0')}';
            return ListTile(
              leading: CircleAvatar(
                backgroundImage: seen.avatar != null ? NetworkImage(seen.avatar!) : null,
                child: seen.avatar == null
                    ? Text(seen.username.isNotEmpty ? seen.username[0].toUpperCase() : '?')
                    : null,
              ),
              title: Text(seen.username),
              subtitle: Text('Seen at $timeText'),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: _searchMode
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search messages...',
                  border: InputBorder.none,
                ),
                onChanged: (value) {
                  context.read<ChatBloc>().add(
                        SearchMessages(
                          conversationId: widget.conversationId,
                          query: value,
                        ),
                      );
                },
              )
            : BlocBuilder<ChatBloc, ChatState>(
                builder: (context, state) {
                  final title = state is MessagesLoaded
                      ? state.conversation.displayName
                      : widget.otherUser.username;
                  return Text(title);
                },
              ),
        actions: [
          IconButton(
            icon: Icon(_searchMode ? Icons.close : Icons.search),
            onPressed: () {
              setState(() => _searchMode = !_searchMode);
              if (!_searchMode) {
                _searchController.clear();
                context
                    .read<ChatBloc>()
                    .add(ClearMessageSearch(widget.conversationId));
              }
            },
          ),
          BlocBuilder<ChatBloc, ChatState>(
            builder: (context, state) {
              final muted = state is MessagesLoaded ? state.conversation.isMuted : false;
              return PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'mute') {
                    context.read<ChatBloc>().add(MuteConversation(widget.conversationId));
                  } else if (value == 'unmute') {
                    context.read<ChatBloc>().add(UnmuteConversation(widget.conversationId));
                  } else if (value == 'delete') {
                    context.read<ChatBloc>().add(DeleteConversation(widget.conversationId));
                    Navigator.pop(context);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: muted ? 'unmute' : 'mute',
                    child: Text(muted ? 'Unmute chat' : 'Mute chat'),
                  ),
                  const PopupMenuItem(value: 'delete', child: Text('Delete chat')),
                ],
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<ChatBloc, ChatState>(
        builder: (context, state) {
          if (state is MessagesLoading) {
            _didInitialScroll = false;
            return const Center(child: CircularProgressIndicator());
          }
          if (state is MessagesError) {
            return Center(child: Text(state.message));
          }
          if (state is! MessagesLoaded) return const SizedBox();

          if (!_didInitialScroll) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToBottom());
            _didInitialScroll = true;
          }

          final messages = state.isSearching ? state.searchResults : state.messages;
          return Column(
            children: [
              Expanded(
                child: messages.isEmpty
                    ? const Center(child: Text('No messages'))
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final m = messages[index];
                          final isOwn = m.isOwn;
                          return GestureDetector(
                            onLongPress: () => _handleLongPress(m),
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
                                      backgroundImage: m.senderAvatar.isNotEmpty
                                          ? NetworkImage(m.senderAvatar)
                                          : null,
                                      child: m.senderAvatar.isEmpty
                                          ? Text(
                                              m.senderName.isNotEmpty
                                                  ? m.senderName[0].toUpperCase()
                                                  : '?',
                                              style: const TextStyle(fontSize: 10),
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.all(10),
                                      constraints: const BoxConstraints(maxWidth: 280),
                                      decoration: BoxDecoration(
                                        color: isOwn ? AppColors.primary : Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          if (!isOwn)
                                            Padding(
                                              padding: const EdgeInsets.only(bottom: 3),
                                              child: Text(
                                                m.senderName,
                                                style: TextStyle(
                                                  color: Colors.grey.shade600,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          if (m.forwardedFrom != null)
                                            Text(
                                              'Forwarded from ${m.forwardedFrom!.senderName}',
                                              style: TextStyle(
                                                color: isOwn ? Colors.white70 : Colors.grey,
                                                fontSize: 10,
                                              ),
                                            ),
                                          if (m.type == MessageType.voice)
                                            InkWell(
                                              onTap: () => _openAudio(m.audioUrl),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    _playingAudioUrl == m.audioUrl
                                                        ? Icons.stop_circle
                                                        : Icons.play_circle_fill,
                                                    color: isOwn
                                                        ? Colors.white
                                                        : AppColors.primary,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    'Voice ${(m.durationMs ?? 0) ~/ 1000}s',
                                                    style: TextStyle(
                                                      color: isOwn
                                                          ? Colors.white
                                                          : Colors.black87,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            )
                                          else
                                            Text(
                                              m.content,
                                              style: TextStyle(
                                                color: isOwn ? Colors.white : Colors.black87,
                                              ),
                                            ),
                                          const SizedBox(height: 4),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                '${m.createdAt.hour.toString().padLeft(2, '0')}:${m.createdAt.minute.toString().padLeft(2, '0')}',
                                                style: TextStyle(
                                                  color: isOwn ? Colors.white70 : Colors.grey,
                                                  fontSize: 11,
                                                ),
                                              ),
                                              if (m.editedAt != null) ...[
                                                const SizedBox(width: 4),
                                                Text(
                                                  'edited',
                                                  style: TextStyle(
                                                    color: isOwn ? Colors.white70 : Colors.grey,
                                                    fontSize: 10,
                                                  ),
                                                ),
                                              ],
                                              if (isOwn) ...[
                                                const SizedBox(width: 4),
                                                GestureDetector(
                                                  onTap: m.isRead && m.seenBy.isNotEmpty
                                                      ? () => _showSeenByDetails(m)
                                                      : null,
                                                  child: Icon(
                                                    m.isRead ? Icons.done_all : Icons.done,
                                                    size: 14,
                                                    color: m.isRead
                                                        ? Colors.blue.shade200
                                                        : Colors.white70,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Container(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 8,
                  top: 8,
                  bottom: MediaQuery.of(context).padding.bottom + 8,
                ),
                color: Colors.white,
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        _isRecording ? Icons.stop_circle_outlined : Icons.mic_none_outlined,
                        color: _isRecording ? Colors.red : Colors.grey.shade700,
                      ),
                      onPressed: _toggleRecord,
                    ),
                    Expanded(
                      child: _isRecording
                          ? Text('Recording... ${_recordSeconds}s')
                          : TextField(
                              controller: _messageController,
                              focusNode: _focusNode,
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
                              onSubmitted: (_) => _sendText(),
                            ),
                    ),
                    BlocBuilder<ChatBloc, ChatState>(
                      builder: (context, state) {
                        final sending = state is MessagesLoaded && state.isSending;
                        if (sending) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          );
                        }
                        return IconButton(
                          icon: const Icon(Icons.send),
                          color: AppColors.primary,
                          onPressed: _isRecording ? null : _sendText,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
