import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../chat/chat_page.dart';
import '../dudie/dudie_conversation_page.dart';

class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final conversations = AppRepository.instance.getConversations();

    final userConversations = conversations
        .where(
          (conversation) =>
              conversation.id != 'conversation-dudie',
        )
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
      ),
      body: SafeArea(
        child: userConversations.isEmpty
            ? ListView(
                padding: EdgeInsets.zero,
                children: [
                  _dudieTile(context),
                  const Divider(height: 1),
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text('No conversations yet'),
                    ),
                  ),
                ],
              )
            : ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: userConversations.length + 1,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _dudieTile(context);
                  }

                  final conversation =
                      userConversations[index - 1];

                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    leading: const CircleAvatar(
                      child: Icon(Icons.person),
                    ),
                    title: Text(
                      conversation.personName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      conversation.lastMessage.isEmpty
                          ? 'Start chat'
                          : conversation.lastMessage,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: conversation.unreadCount > 0
                        ? CircleAvatar(
                            radius: 11,
                            child: Text(
                              conversation.unreadCount > 99
                                  ? '99+'
                                  : '${conversation.unreadCount}',
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        : null,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatPage(
                            conversationId: conversation.id,
                            title: conversation.personName,
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
      ),
    );
  }

  static Widget _dudieTile(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      leading: const CircleAvatar(
        child: Text(
          '🐥',
          style: TextStyle(fontSize: 22),
        ),
      ),
      title: const Text(
        'DUDIE 🐥',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: const Text(
        'Official DUDIVO account',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(Icons.verified_rounded),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const DudieConversationPage(),
          ),
        );
      },
    );
  }
}
