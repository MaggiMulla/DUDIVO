import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/friend_request.dart';
import '../../core/services/friend_request_service.dart';
import '../../core/services/friend_service.dart';

class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  String get currentUserId => AppRepository.currentUserId;

  String _displayName(String userId) {
    for (final person in AppRepository.instance.discoverUsers) {
      if (person.id == userId) {
        return person.name.isEmpty ? userId : person.name;
      }
    }
    return userId;
  }

  String _username(String userId) {
    for (final person in AppRepository.instance.discoverUsers) {
      if (person.id == userId) {
        return person.username;
      }
    }
    return '';
  }

  void _accept(FriendRequest request) {
    final accepted = FriendRequestService.accept(request.id);

    if (accepted) {
      FriendService.add(
        currentUserId,
        request.senderId,
      );
    }

    setState(() {});
  }

  void _decline(FriendRequest request) {
    FriendRequestService.decline(request.id);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final friendIds = FriendService.allFor(currentUserId);
    final incoming = FriendRequestService.incoming(currentUserId);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Friends',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (incoming.isNotEmpty) ...[
            const Text(
              'Friend requests',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            ...incoming.map(
              (request) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.person_add_alt_1_rounded),
                  ),
                  title: Text(
                    _displayName(request.senderId),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    _username(request.senderId).isEmpty
                        ? 'Wants to be your friend'
                        : '@${_username(request.senderId)}',
                  ),
                  trailing: Wrap(
                    spacing: 0,
                    children: [
                      IconButton(
                        tooltip: 'Accept',
                        onPressed: () => _accept(request),
                        icon: const Icon(Icons.check_rounded),
                      ),
                      IconButton(
                        tooltip: 'Decline',
                        onPressed: () => _decline(request),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
          const Text(
            'Friends',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          if (friendIds.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text('No friends yet'),
              ),
            )
          else
            ...friendIds.map(
              (userId) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.person),
                  ),
                  title: Text(
                    _displayName(userId),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: _username(userId).isEmpty
                      ? null
                      : Text('@${_username(userId)}'),
                  trailing: const Icon(
                    Icons.people_alt_outlined,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
