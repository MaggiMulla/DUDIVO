import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/echo_request.dart';
import '../../core/services/echo_request_service.dart';
import '../../core/services/echo_service.dart';
import '../profile/profile_navigation.dart';

class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  bool _loading = true;
  bool _busy = false;

  String get currentUserId => AppRepository.currentUserId;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _refresh() async {
    try {
      await EchoRequestService.refreshCurrentUser();
    } catch (error) {
      _message('Could not refresh Echoes: $error');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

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
      if (person.id == userId) return person.username;
    }
    return '';
  }

  Future<void> _accept(EchoRequest request) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final accepted = await EchoRequestService.accept(request.id);
      if (accepted) {
        _message('Echo request accepted.');
      }
    } catch (error) {
      _message('Could not accept request: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline(EchoRequest request) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      await EchoRequestService.decline(request.id);
    } catch (error) {
      _message('Could not dismiss request: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel(EchoRequest request) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      await EchoRequestService.cancel(request.id);
    } catch (error) {
      _message('Could not cancel request: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(String userId) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      await EchoService.remove(currentUserId, userId);
      _message('Echo connection removed.');
    } catch (error) {
      _message('Could not remove Echo: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openProfile(String userId) async {
    await ProfileNavigation.open(context, userId);
  }

  @override
  Widget build(BuildContext context) {
    final echoIds = EchoService.allFor(currentUserId);
    final incoming = EchoRequestService.incoming(currentUserId);
    final outgoing = EchoRequestService.outgoing(currentUserId);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Echoes',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (_loading &&
                incoming.isEmpty &&
                outgoing.isEmpty &&
                echoIds.isEmpty)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              ),

            if (incoming.isNotEmpty) ...[
              const Text(
                'Fav Of requests',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ...incoming.map(
                (request) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.graphic_eq_rounded),
                    ),
                    title: Text(
                      _displayName(request.senderId),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      _username(request.senderId).isEmpty
                          ? 'Sent you a Fav Of Request'
                          : '@${_username(request.senderId)}',
                    ),
                    onTap: () => _openProfile(request.senderId),
                    trailing: Wrap(
                      children: [
                        IconButton(
                          tooltip: 'Accept Fav Of',
                          onPressed: _busy ? null : () => _accept(request),
                          icon: const Icon(Icons.check_rounded),
                        ),
                        IconButton(
                          tooltip: 'Dismiss',
                          onPressed: _busy ? null : () => _decline(request),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],

            if (outgoing.isNotEmpty) ...[
              const Text(
                'Sent requests',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ...outgoing.map(
                (request) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.hourglass_top_rounded),
                    ),
                    title: Text(
                      _displayName(request.receiverId),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text('Fav Of Request pending'),
                    onTap: () => _openProfile(request.receiverId),
                    trailing: TextButton(
                      onPressed: _busy ? null : () => _cancel(request),
                      child: const Text('Cancel'),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],

            const Text(
              'Your Fav Of',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),

            if (echoIds.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.graphic_eq_rounded, size: 46),
                      SizedBox(height: 12),
                      Text(
                        'No Fav Of yet',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Connect with people and build your Fav Of list.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              ...echoIds.map(
                (userId) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.graphic_eq_rounded),
                    ),
                    title: Text(
                      _displayName(userId),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: _username(userId).isEmpty
                        ? const Text('Fav Of connected')
                        : Text('@${_username(userId)}'),
                    trailing: IconButton(
                      tooltip: 'Remove Fav Of',
                      icon: const Icon(Icons.more_horiz_rounded),
                      onPressed: _busy ? null : () => _showEchoOptions(userId),
                    ),
                    onTap: () => _openProfile(userId),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEchoOptions(String userId) async {
    final name = _displayName(userId);

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Wrap(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: const Text('View profile'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openProfile(userId);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.remove_circle_outline_rounded),
                  title: Text('Remove $name'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _remove(userId);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
