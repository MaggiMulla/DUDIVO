import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/person.dart';
import '../chat/chat_page.dart';
import '../profile/profile_navigation.dart';
import 'widgets/user_card.dart';

class DiscoverPage extends StatefulWidget {
  final String? initialQuery;

  const DiscoverPage({super.key, this.initialQuery});

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  late final TextEditingController searchController;

  String query = '';
  bool onlyAvailable = false;

  @override
  void initState() {
    super.initState();

    searchController = TextEditingController(text: widget.initialQuery ?? '');

    query = searchController.text;

    searchController.addListener(() {
      setState(() {
        query = searchController.text;
      });
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  List<Person> _filterPeople(List<Person> people) {
    final q = query.trim().toLowerCase();

    return people.where((person) {
      if (onlyAvailable) {
        final status = person.status.toLowerCase();

        if (status != 'online' && status != 'available') {
          return false;
        }
      }

      if (q.isEmpty) {
        return true;
      }

      return person.name.toLowerCase().contains(q) ||
          person.username.toLowerCase().contains(q) ||
          person.profileCode.toLowerCase().contains(q) ||
          person.bio.toLowerCase().contains(q) ||
          person.interests.any(
            (interest) => interest.toLowerCase().contains(q),
          );
    }).toList();
  }

  void _openPerson(Person person) {
    final conversation = AppRepository.instance.createConversation(person);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ChatPage(conversationId: conversation.id, title: person.name),
      ),
    );
  }

  Future<void> _showPersonActions(Person person) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final displayName = person.name.trim();

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: Wrap(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    child: Text(
                      displayName.isEmpty ? '?' : displayName[0].toUpperCase(),
                    ),
                  ),
                  title: Text(
                    person.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: person.username.trim().isEmpty
                      ? null
                      : Text('@${person.username.replaceFirst('@', '')}'),
                ),

                const Divider(),

                ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: const Text('View profile'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();

                    ProfileNavigation.openPerson(context, person);
                  },
                ),

                ListTile(
                  leading: const Icon(Icons.chat_bubble_outline_rounded),
                  title: const Text('Send message'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _openPerson(person);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final people = _filterPeople(AppRepository.instance.discoverUsers);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Discover',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: searchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search people or interests',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        onPressed: searchController.clear,
                        icon: const Icon(Icons.clear_rounded),
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: Row(
              children: [
                FilterChip(
                  selected: onlyAvailable,
                  onSelected: (value) {
                    setState(() {
                      onlyAvailable = value;
                    });
                  },
                  avatar: const Icon(Icons.circle, size: 10),
                  label: const Text('Active now'),
                ),

                const SizedBox(width: 8),

                if (query.isNotEmpty)
                  Text(
                    '${people.length} found',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),

          Expanded(
            child: people.isEmpty
                ? _EmptyDiscoverState(
                    hasFilter: query.isNotEmpty || onlyAvailable,
                    onClear: () {
                      searchController.clear();

                      setState(() {
                        onlyAvailable = false;
                      });
                    },
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: people.length,
                    itemBuilder: (context, index) {
                      final person = people[index];

                      return GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onLongPress: () => _showPersonActions(person),
                        child: UserCard(
                          name: person.name,
                          username: person.username,
                          status: person.status,
                          interests: person.interests,
                          bio: person.bio,
                          onTap: () => _openPerson(person),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _EmptyDiscoverState extends StatelessWidget {
  final bool hasFilter;
  final VoidCallback onClear;

  const _EmptyDiscoverState({required this.hasFilter, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasFilter
                  ? Icons.search_off_rounded
                  : Icons.people_outline_rounded,
              size: 58,
              color: Theme.of(context).colorScheme.primary,
            ),

            const SizedBox(height: 16),

            Text(
              hasFilter ? 'No people found' : 'No people to discover yet',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),

            const SizedBox(height: 7),

            Text(
              hasFilter
                  ? 'Try another name, interest, or remove the filter.'
                  : 'New people will appear here when they are available.',
              textAlign: TextAlign.center,
            ),

            if (hasFilter) ...[
              const SizedBox(height: 16),

              OutlinedButton(
                onPressed: onClear,
                child: const Text('Clear filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
