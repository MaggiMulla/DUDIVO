import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/conversation.dart';
import '../../core/models/person.dart';
import '../../core/services/echo_service.dart';
import '../chat/chat_page.dart';
import '../profile/profile_navigation.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  final AppRepository repository = AppRepository.instance;
  final TextEditingController _searchController = TextEditingController();

  String _query = '';

  @override
  void initState() {
    super.initState();

    _searchController.addListener(() {
      if (!mounted) return;

      setState(() {
        _query = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Conversation> _filteredConversations(List<Conversation> conversations) {
    if (_query.isEmpty) {
      return conversations;
    }

    return conversations.where((conversation) {
      return conversation.personName.toLowerCase().contains(_query) ||
          conversation.lastMessage.toLowerCase().contains(_query);
    }).toList();
  }

  List<Person> _onlinePeople(List<Person> people) {
    return people.where((person) {
      final status = person.status.trim().toLowerCase();

      return status == 'online' ||
          status == 'available' ||
          person.availableForCalls;
    }).toList();
  }

  Person? _personForId(String userId) {
    for (final person in repository.getPeople()) {
      if (person.id == userId) {
        return person;
      }
    }

    return null;
  }

  Future<void> _openChat(Person person) async {
    final conversation = repository.createConversation(person);

    if (!mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ChatPage(conversationId: conversation.id, title: person.name),
      ),
    );

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openConversation(Conversation conversation) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatPage(
          conversationId: conversation.id,
          title: conversation.personName,
        ),
      ),
    );

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openProfile(String userId) async {
    await ProfileNavigation.open(context, userId);
  }

  String _initial(String value) {
    final trimmed = value.trim();

    if (trimmed.isEmpty) {
      return '?';
    }

    return trimmed[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final people = repository.getPeople();
    final conversations = _filteredConversations(repository.getConversations());

    final onlinePeople = _onlinePeople(people);

    final currentUserId = AppRepository.currentUserId;

    final echoIds = EchoService.allFor(currentUserId);

    final echoes = echoIds.map(_personForId).whereType<Person>().toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const Text(
          'Chats',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await EchoService.refreshCurrentUser();
          if (mounted) {
            setState(() {});
          }
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search chats',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear',
                            onPressed: _searchController.clear,
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
            ),

            // DUDIE quick access.
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: _DudieCard(
                  onTap: () {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          behavior: SnackBarBehavior.floating,
                          content: Text('DUDIE is getting ready for you.'),
                        ),
                      );
                  },
                ),
              ),
            ),

            if (_query.isEmpty && onlinePeople.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: _SectionHeader(
                  title: 'People online',
                  subtitle: 'Start a conversation',
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 112,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    scrollDirection: Axis.horizontal,
                    itemCount: onlinePeople.length > 12
                        ? 12
                        : onlinePeople.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final person = onlinePeople[index];

                      return _OnlinePersonCard(
                        person: person,
                        onTap: () => _openChat(person),
                        onLongPress: () => _openProfile(person.id),
                      );
                    },
                  ),
                ),
              ),
            ],

            if (_query.isEmpty && echoes.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: _SectionHeader(
                  title: 'Your Echoes',
                  subtitle:
                      '${echoes.length} connection${echoes.length == 1 ? '' : 's'}',
                ),
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final person = echoes[index];

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Card(
                      child: ListTile(
                        onTap: () => _openChat(person),
                        onLongPress: () => _openProfile(person.id),
                        leading: CircleAvatar(
                          child: Text(_initial(person.name)),
                        ),
                        title: Text(
                          person.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          person.username.trim().isEmpty
                              ? 'Echo connection'
                              : '@${person.username}',
                        ),
                        trailing: const Icon(Icons.chat_bubble_outline_rounded),
                      ),
                    ),
                  );
                }, childCount: echoes.length > 5 ? 5 : echoes.length),
              ),
            ],

            SliverToBoxAdapter(
              child: _SectionHeader(
                title: _query.isEmpty ? 'Recent chats' : 'Search results',
                subtitle: _query.isEmpty
                    ? 'Your conversations'
                    : '${conversations.length} found',
              ),
            ),

            if (conversations.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyChatsState(
                  searching: _query.isNotEmpty,
                  onClear: _query.isNotEmpty ? _searchController.clear : null,
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final conversation = conversations[index];

                  final person = _personForId(conversation.personId);
                  final status = person?.status.trim().toLowerCase() ?? '';
                  final isOnline = status == 'online' || status == 'available';

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Card(
                      child: ListTile(
                        onTap: () => _openConversation(conversation),
                        onLongPress: () => _openProfile(conversation.personId),
                        leading: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            CircleAvatar(
                              child: Text(_initial(conversation.personName)),
                            ),
                            if (isOnline)
                              Positioned(
                                right: -1,
                                bottom: -1,
                                child: Container(
                                  width: 13,
                                  height: 13,
                                  decoration: BoxDecoration(
                                    color: Colors.green,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.surface,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        title: Text(
                          conversation.personName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          conversation.lastMessage.trim().isEmpty
                              ? 'Start chatting'
                              : conversation.lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: conversation.unreadCount > 0
                            ? CircleAvatar(
                                radius: 11,
                                child: Text(
                                  conversation.unreadCount > 9
                                      ? '9+'
                                      : '${conversation.unreadCount}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              )
                            : const Icon(Icons.chevron_right_rounded),
                      ),
                    ),
                  );
                }, childCount: conversations.length),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  const _SectionHeader({required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          if (subtitle != null)
            Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _DudieCard extends StatelessWidget {
  final VoidCallback onTap;

  const _DudieCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 28,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DUDIE',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Your DUDIVO companion',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 17),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnlinePersonCard extends StatelessWidget {
  final Person person;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _OnlinePersonCard({
    required this.person,
    required this.onTap,
    required this.onLongPress,
  });

  String get _initial {
    final name = person.name.trim();
    return name.isEmpty ? '?' : name[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 78,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(radius: 28, child: Text(_initial)),
                Positioned(
                  right: 1,
                  bottom: 1,
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context).colorScheme.surface,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              person.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyChatsState extends StatelessWidget {
  final bool searching;
  final VoidCallback? onClear;

  const _EmptyChatsState({required this.searching, this.onClear});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              searching
                  ? Icons.search_off_rounded
                  : Icons.chat_bubble_outline_rounded,
              size: 58,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              searching ? 'No chats found' : 'Your chats will appear here',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 7),
            Text(
              searching
                  ? 'Try another name or clear your search.'
                  : 'Connect with someone and start a conversation.',
              textAlign: TextAlign.center,
            ),
            if (onClear != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onClear,
                child: const Text('Clear search'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
