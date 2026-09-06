import 'package:flutter/material.dart';

import '../../core/services/firebase_message_service.dart';
import '../../core/services/safety_service.dart';
import '../chat/widgets/message_bubble.dart';
import '../profile/profile_page.dart';

class ChatPage extends StatefulWidget {
  final String conversationId;
  final String title;

  const ChatPage({
    super.key,
    required this.conversationId,
    required this.title,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final messageService = FirebaseMessageService.instance;

  bool _sending = false;
  bool _hasText = false;

  String get remoteUserId {
    const prefix = 'conversation-';

    if (widget.conversationId.startsWith(prefix)) {
      return widget.conversationId.substring(prefix.length);
    }

    return widget.conversationId;
  }

  @override
  void initState() {
    super.initState();

    controller.addListener(_handleTextChanged);
  }

  void _handleTextChanged() {
    final hasText = controller.text.trim().isNotEmpty;

    if (_hasText != hasText && mounted) {
      setState(() {
        _hasText = hasText;
      });
    }
  }

  void _openProfile() {
    final userId = remoteUserId.trim();

    if (userId.isEmpty) {
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfilePage(editable: false, profileUserId: userId),
      ),
    );
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    controller
      ..removeListener(_handleTextChanged)
      ..dispose();

    _scrollController.dispose();

    super.dispose();
  }

  Future<void> send() async {
    final text = controller.text.trim();

    if (text.isEmpty || _sending) {
      return;
    }

    final currentUserId = messageService.currentUserId;
    final targetUserId = remoteUserId.trim();

    if (currentUserId.isEmpty || targetUserId.isEmpty) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Unable to determine the conversation recipient.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    if (!SafetyService.instance.canInteract(
      firstUserId: currentUserId,
      secondUserId: targetUserId,
    )) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'You cannot send messages because one of these users has been blocked.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    setState(() {
      _sending = true;
    });

    try {
      await messageService.sendMessage(
        conversationId: widget.conversationId,
        toUserId: targetUserId,
        text: text,
      );

      controller.clear();
      _scrollToLatest();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Unable to send message: $error'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Say hey to ${widget.title}',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Your conversation starts here.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Material(
        elevation: 8,
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    minLines: 1,
                    maxLines: 5,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.newline,
                    decoration: InputDecoration(
                      hintText: 'Message ${widget.title}',
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: _sending
                      ? const Padding(
                          key: ValueKey('sending'),
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton.filled(
                          key: const ValueKey('send'),
                          tooltip: 'Send',
                          onPressed: _hasText ? send : null,
                          icon: const Icon(Icons.send_rounded),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        titleSpacing: 8,
        title: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _openProfile,
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                child: Text(
                  widget.title.trim().isEmpty
                      ? '?'
                      : widget.title.trim()[0].toUpperCase(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'View profile',
            onPressed: _openProfile,
            icon: const Icon(Icons.person_outline_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder(
              stream: messageService.watchMessages(widget.conversationId),
              builder: (context, snapshot) {
                final messages = snapshot.data ?? const [];

                if (messages.isEmpty) {
                  return _buildEmptyState(context);
                }

                _scrollToLatest();

                return ListView.builder(
                  controller: _scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];

                    return MessageBubble(
                      text: message.text,
                      mine: message.senderId == messageService.currentUserId,
                    );
                  },
                );
              },
            ),
          ),
          _buildComposer(context),
        ],
      ),
    );
  }
}
