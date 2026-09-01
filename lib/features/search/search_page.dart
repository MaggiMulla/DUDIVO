import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/person.dart';
import '../profile/profile_navigation.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final repository = AppRepository.instance;

  String query = '';

  List<Person> get users {
    return repository.searchPeople(query);
  }

  @override
  Widget build(BuildContext context) {
    final results = users;

    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search name, username or profile code',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                setState(() {
                  query = value;
                });
              },
            ),
          ),

          if (!repository.profileSettings.discoverable)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.visibility_off),
                  SizedBox(width: 8),
                  Expanded(child: Text('Your profile is hidden from search.')),
                ],
              ),
            ),

          Expanded(
            child: results.isEmpty
                ? Center(
                    child: Text(
                      query.trim().isEmpty
                          ? 'No users to show'
                          : 'No users found',
                    ),
                  )
                : ListView.builder(
                    itemCount: results.length,
                    itemBuilder: (context, index) {
                      final user = results[index];

                      final displayName = user.name.trim();

                      return ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            displayName.isEmpty
                                ? '?'
                                : displayName[0].toUpperCase(),
                          ),
                        ),
                        title: Text(user.name),
                        subtitle: Text(user.username),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 90),
                              child: Text(
                                user.profileCode,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                        onTap: () =>
                            ProfileNavigation.openPerson(context, user),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
