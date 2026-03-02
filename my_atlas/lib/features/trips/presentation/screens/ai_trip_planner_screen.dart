import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/ai_chat_service.dart';
import '../bloc/trip_bloc.dart';
import '../bloc/trip_event.dart';

/// Ecran de chat cu AI pentru planificarea călătoriilor
class AiTripPlannerScreen extends StatefulWidget {
  final String? initialDestination;
  final String? conversationId; // Pentru a încărca o conversație existentă

  const AiTripPlannerScreen({
    super.key,
    this.initialDestination,
    this.conversationId,
  });

  @override
  State<AiTripPlannerScreen> createState() => _AiTripPlannerScreenState();
}

class _AiTripPlannerScreenState extends State<AiTripPlannerScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _isLoading = false;
  bool _aiAvailable = true;
  String? _conversationId;
  bool _hasItinerary = false; // Track dacă AI a generat un itinerariu

  @override
  void initState() {
    super.initState();
    _checkAiHealth();
    _initializeConversation();
  }

  Future<void> _checkAiHealth() async {
    final available = await aiChatService.checkHealth();
    if (mounted) {
      setState(() => _aiAvailable = available);
    }
  }

  Future<void> _initializeConversation() async {
    if (widget.conversationId != null) {
      // Încărcăm conversația existentă
      await _loadConversation(widget.conversationId!);
    } else {
      // Creăm o conversație nouă
      await _createNewConversation();
    }
  }

  Future<void> _createNewConversation() async {
    try {
      final conversation = await aiChatService.createConversation();
      if (mounted) {
        setState(() {
          _conversationId = conversation.id;
        });
        _addWelcomeMessage();
      }
    } catch (e) {
      print('❌ Error creating conversation: $e');
      // Fallback - folosim modul fără persistență
      _addWelcomeMessage();
    }
  }

  Future<void> _loadConversation(String conversationId) async {
    try {
      final conversation = await aiChatService.getConversation(conversationId);
      if (mounted && conversation != null) {
        setState(() {
          _conversationId = conversation.id;
          _messages.clear();
          _messages.addAll(conversation.messages);
          _checkForItinerary();
        });
        _scrollToBottom();
      }
    } catch (e) {
      print('❌ Error loading conversation: $e');
      _addWelcomeMessage();
    }
  }

  void _addWelcomeMessage() {
    String welcomeText = '''Salut! 👋 Sunt asistentul tău de călătorie.

Te pot ajuta să:
• 🗺️ Planific itinerarii personalizate
• 🏨 Recomand locuri de cazare și restaurante
• 🎯 Descopăr atracții și activități
• 💰 Estimez bugete de călătorie

Spune-mi unde vrei să mergi și cât timp ai la dispoziție, iar eu voi crea un plan perfect pentru tine!''';

    if (widget.initialDestination != null) {
      welcomeText +=
          '\n\nVăd că te interesează **${widget.initialDestination}**. Câte zile ai în plan?';
    }

    setState(() {
      _messages.add(ChatMessage.assistant(welcomeText));
    });
  }

  void _checkForItinerary() {
    // Verificăm dacă vreun mesaj conține un itinerariu (caută pattern-uri specifice)
    for (final message in _messages) {
      if (message.role == 'assistant' && 
          (message.content.contains('📅') || 
           message.content.contains('Ziua 1') ||
           message.content.contains('🕐'))) {
        setState(() => _hasItinerary = true);
        return;
      }
    }
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _isLoading) return;

    setState(() {
      _messages.add(ChatMessage.user(message));
      _isLoading = true;
    });

    _messageController.clear();
    _scrollToBottom();

    try {
      String response;
      
      if (_conversationId != null) {
        // Folosim conversația persistentă
        response = await aiChatService.sendMessageToConversation(
          _conversationId!,
          message,
        );
      } else {
        // Fallback fără persistență
        final history = _messages.length > 11
            ? _messages.sublist(_messages.length - 11, _messages.length - 1)
            : _messages.sublist(0, _messages.length - 1);

        response = await aiChatService.sendMessage(
          message,
          conversationHistory: history,
        );
      }

      if (mounted) {
        setState(() {
          _messages.add(ChatMessage.assistant(response));
          _isLoading = false;
        });
        _checkForItinerary();
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(ChatMessage.assistant(
            '❌ Oops! A apărut o eroare. Te rog încearcă din nou.\n\nDetalii: $e',
          ));
          _isLoading = false;
        });
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showSaveTripDialog() {
    final titleController = TextEditingController();
    final budgetController = TextEditingController();
    DateTime selectedDate = DateTime.now();

    // Încearcă să extragă destinația din conversație
    String suggestedTitle = '';
    for (final message in _messages) {
      if (message.role == 'user') {
        final lower = message.content.toLowerCase();
        if (lower.contains('bucurești')) suggestedTitle = 'Trip to București';
        else if (lower.contains('cluj')) suggestedTitle = 'Trip to Cluj';
        else if (lower.contains('brașov')) suggestedTitle = 'Trip to Brașov';
        else if (lower.contains('timișoara')) suggestedTitle = 'Trip to Timișoara';
        else if (lower.contains('sibiu')) suggestedTitle = 'Trip to Sibiu';
        else if (lower.contains('constanța') || lower.contains('mare')) suggestedTitle = 'Beach Trip';
        else if (lower.contains('munți') || lower.contains('carpați')) suggestedTitle = 'Mountain Adventure';
        if (suggestedTitle.isNotEmpty) break;
      }
    }
    titleController.text = suggestedTitle;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          left: 20,
          right: 20,
          top: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Text('✨', style: TextStyle(fontSize: 24)),
                SizedBox(width: 8),
                Text(
                  'Save as Trip',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'AI-ul va crea automat activitățile din itinerariu',
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Trip Name',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.flight_takeoff),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: budgetController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Budget (€) - optional',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.euro),
              ),
            ),
            const SizedBox(height: 16),
            StatefulBuilder(
              builder: (context, setState) => ListTile(
                title: Text("Start Date: ${DateFormat('d MMM yyyy').format(selectedDate)}"),
                trailing: const Icon(Icons.calendar_today),
                shape: RoundedRectangleBorder(
                  side: const BorderSide(color: Colors.grey),
                  borderRadius: BorderRadius.circular(4),
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() => selectedDate = picked);
                  }
                },
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: () async {
                if (titleController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter a trip name')),
                  );
                  return;
                }

                Navigator.pop(ctx);
                await _createTripFromConversation(
                  titleController.text,
                  selectedDate,
                  double.tryParse(budgetController.text),
                );
              },
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.save, color: Colors.white),
                  SizedBox(width: 8),
                  Text('Create Trip', style: TextStyle(fontSize: 16, color: Colors.white)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createTripFromConversation(String title, DateTime startDate, double? budget) async {
    if (_conversationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot save - no active conversation')),
      );
      return;
    }

    try {
      // Arătăm loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Creating your trip...'),
                ],
              ),
            ),
          ),
        ),
      );

      final trip = await aiChatService.createTripFromConversation(
        _conversationId!,
        title: title,
        startDate: startDate,
        budget: budget,
      );

      if (mounted) {
        Navigator.pop(context); // Închide loading

        if (trip != null) {
          // Refresh trips list
          context.read<TripBloc>().add(LoadTrips());
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Trip "$title" created!',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.green,
              action: SnackBarAction(
                label: 'View',
                textColor: Colors.white,
                onPressed: () {
                  Navigator.pop(context); // Înapoi la lista de trips
                },
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Închide loading
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error creating trip: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showQuickPrompts() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '💡 Sugestii rapide',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildQuickPrompt(
              '🏰 Weekend în București',
              'Vreau un itinerariu pentru un weekend în București. Mă interesează cultura și mâncarea bună.',
            ),
            _buildQuickPrompt(
              '🏔️ Aventură în munți',
              'Planifică o excursie de 3 zile în munții Carpați. Îmi place drumeția și natura.',
            ),
            _buildQuickPrompt(
              '🌊 Relaxare la mare',
              'Vreau 5 zile la mare în România, cu plaje liniștite și restaurante bune.',
            ),
            _buildQuickPrompt(
              '🏛️ City break Europa',
              'Recomandă-mi un city break de 4 zile într-un oraș european, buget mediu.',
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickPrompt(String title, String prompt) {
    return InkWell(
      onTap: () {
        Navigator.pop(context);
        _messageController.text = prompt;
        _sendMessage();
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Colors.blue.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blue.withOpacity(0.3)),
        ),
        child: Text(title, style: const TextStyle(fontSize: 15)),
      ),
    );
  }

  void _showConversationHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AiConversationsListScreen(),
      ),
    );
  }

  void _startNewConversation() {
    setState(() {
      _messages.clear();
      _conversationId = null;
      _hasItinerary = false;
    });
    _createNewConversation();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🤖 AI Planner'),
        actions: [
          if (!_aiAvailable)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.warning, size: 16, color: Colors.orange),
                  SizedBox(width: 4),
                  Text('Offline', style: TextStyle(color: Colors.orange, fontSize: 12)),
                ],
              ),
            ),
          // Buton istoric conversații
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: _showConversationHistory,
            tooltip: 'Conversation History',
          ),
          IconButton(
            icon: const Icon(Icons.lightbulb_outline),
            onPressed: _showQuickPrompts,
            tooltip: 'Quick Suggestions',
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _startNewConversation,
            tooltip: 'New Conversation',
          ),
        ],
      ),
      body: Column(
        children: [
          // Lista de mesaje
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + (_isLoading ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length && _isLoading) {
                  return _buildTypingIndicator();
                }
                return _buildMessageBubble(_messages[index]);
              },
            ),
          ),

          // Buton Save Trip (dacă există itinerariu)
          if (_hasItinerary && !_isLoading)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _showSaveTripDialog,
                  icon: const Icon(Icons.bookmark_add, color: Colors.white),
                  label: const Text('Save this itinerary as Trip', 
                    style: TextStyle(color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),

          // Input area
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: InputDecoration(
                        hintText: 'Ask me about your trip...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Colors.grey.withOpacity(0.1),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      maxLines: null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: const BoxDecoration(
                      color: Colors.blue,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send, color: Colors.white),
                      onPressed: _isLoading ? null : _sendMessage,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage message) {
    final isUser = message.role == 'user';

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.85,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser) ...[
              const CircleAvatar(
                radius: 16,
                backgroundColor: Colors.blue,
                child: Text('🤖', style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: GestureDetector(
                onLongPress: () {
                  Clipboard.setData(ClipboardData(text: message.content));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Message copied!'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isUser
                        ? Colors.blue
                        : Colors.grey.withOpacity(0.15),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isUser ? 16 : 4),
                      bottomRight: Radius.circular(isUser ? 4 : 16),
                    ),
                  ),
                  child: SelectableText(
                    message.content,
                    style: TextStyle(
                      color: isUser ? Colors.white : null,
                      fontSize: 15,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            ),
            if (isUser) ...[
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 16,
                backgroundColor: Colors.blue.withOpacity(0.2),
                child: const Icon(Icons.person, size: 18, color: Colors.blue),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 16,
              backgroundColor: Colors.blue,
              child: Text('🤖', style: TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.15),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 40,
                    child: Text('...', style: TextStyle(fontSize: 20)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ecran pentru lista de conversații salvate
class AiConversationsListScreen extends StatefulWidget {
  const AiConversationsListScreen({super.key});

  @override
  State<AiConversationsListScreen> createState() => _AiConversationsListScreenState();
}

class _AiConversationsListScreenState extends State<AiConversationsListScreen> {
  List<AiConversation> _conversations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    try {
      final conversations = await aiChatService.getConversations();
      if (mounted) {
        setState(() {
          _conversations = conversations;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading conversations: $e')),
        );
      }
    }
  }

  Future<void> _deleteConversation(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Conversation'),
        content: const Text('Are you sure you want to delete this conversation?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await aiChatService.deleteConversation(id);
      _loadConversations();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Conversation History'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _conversations.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey[300]),
                      const SizedBox(height: 16),
                      const Text('No conversations yet'),
                      const SizedBox(height: 8),
                      const Text('Start a new chat with AI!', 
                        style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _conversations.length,
                  itemBuilder: (context, index) {
                    final conversation = _conversations[index];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: conversation.generatedTripId != null
                            ? Colors.green.withOpacity(0.2)
                            : Colors.blue.withOpacity(0.2),
                        child: Icon(
                          conversation.generatedTripId != null
                              ? Icons.check_circle
                              : Icons.chat,
                          color: conversation.generatedTripId != null
                              ? Colors.green
                              : Colors.blue,
                        ),
                      ),
                      title: Text(
                        conversation.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        DateFormat('MMM d, yyyy - HH:mm').format(conversation.updatedAt),
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => _deleteConversation(conversation.id),
                      ),
                      onTap: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (context) => AiTripPlannerScreen(
                              conversationId: conversation.id,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}
