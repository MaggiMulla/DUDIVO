
import 'package:flutter/material.dart';

import '../../core/services/firebase_message_service.dart';
import '../chat/widgets/message_bubble.dart';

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
  final controller = TextEditingController();
  final messageService = FirebaseMessageService.instance;

  bool _sending = false;

  String get remoteUserId {
    const prefix = 'conversation-';

    if (widget.conversationId.startsWith(prefix)) {
      return widget.conversationId.substring(prefix.length);
    }

    return widget.conversationId;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = controller.text.trim();

    if (text.isEmpty || _sending) {
      return;
    }

    setState(() {
      _sending = true;
    });

    try {
      await messageService.sendMessage(
        conversationId: widget.conversationId,
        toUserId: remoteUserId,
        text: text,
      );

      controller.clear();
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder(
                stream: messageService.watchMessages(
                  widget.conversationId,
                ),
                builder: (context, snapshot) {
                  final messages = snapshot.data ?? const [];

                  if (messages.isEmpty) {
                    return const Center(
                      child: Text('Start conversation'),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      12,
                      16,
                      12,
                      16,
                    ),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];

                      return MessageBubble(
                        text: message.text,
                        mine: message.senderId ==
                            messageService.currentUserId,
                      );
                    },
                  );
                },
              ),
            ),

            Material(
              elevation: 8,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    12,
                    8,
                    8,
                    8,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          minLines: 1,
                          maxLines: 5,
                          keyboardType: TextInputType.multiline,
                          textInputAction:
                              TextInputAction.newline,
                          decoration: InputDecoration(
                            hintText: 'Message',
                            filled: true,
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding:
                                const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                          ),
                          onSubmitted: (_) => send(),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Send',
                        onPressed: _sending ? null : send,
                        icon: _sending
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
