import 'package:flutter/material.dart';

import '../../core/models/voice_room.dart';
import '../../core/services/voice_room_service.dart';
import 'voice_room_page.dart';

class VoiceRoomsPage extends StatefulWidget {
  const VoiceRoomsPage({super.key});

  @override
  State<VoiceRoomsPage> createState() => _VoiceRoomsPageState();
}

class _VoiceRoomsPageState extends State<VoiceRoomsPage> {
  final service = VoiceRoomService.instance;

  static const currentUserId = 'me';
  static const currentUserName = 'You';

  void openRoom(VoiceRoom room) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VoiceRoomPage(
          roomId: room.id,
          title: room.title,
          subtitle: room.topic,
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void createRoom() {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    final topicController = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            20 + MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Start a Circle',
                style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Room name',
                  hintText: 'What do you want to talk about?',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descriptionController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: topicController,
                decoration: const InputDecoration(
                  labelText: 'Topic',
                  hintText: 'Optional topic',
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: () {
                    final title = titleController.text.trim();

                    if (title.isEmpty) {
                      return;
                    }

                    final room = service.create(
                      title: title,
                      description: descriptionController.text.trim(),
                      hostId: currentUserId,
                      hostName: currentUserName,
                      topic: topicController.text.trim().isEmpty
                          ? null
                          : topicController.text.trim(),
                    );

                    Navigator.pop(sheetContext);

                    openRoom(room);
                  },
                  child: const Text('Start room'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final rooms = service.liveRooms;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Circles',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Start a Circle',
            onPressed: createRoom,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      body: rooms.isEmpty
          ? _EmptyRooms(onCreate: createRoom)
          : RefreshIndicator(
              onRefresh: () async {
                setState(() {});
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: LinearGradient(
                        colors: [
                          theme.colorScheme.primaryContainer,
                          theme.colorScheme.secondaryContainer,
                        ],
                      ),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.graphic_eq_rounded, size: 32),
                        SizedBox(height: 12),
                        Text(
                          'Find your Circle',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Listen, join the stage, '
                          'chat with the room, and '
                          'meet people around topics '
                          'you enjoy.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    '${rooms.length} live room'
                    '${rooms.length == 1 ? '' : 's'}',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...rooms.map(
                    (room) =>
                        _RoomCard(room: room, onTap: () => openRoom(room)),
                  ),
                ],
              ),
            ),
      floatingActionButton: rooms.isEmpty
          ? FloatingActionButton.extended(
              onPressed: createRoom,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Start a Circle'),
            )
          : null,
    );
  }
}

class _RoomCard extends StatelessWidget {
  final VoiceRoom room;
  final VoidCallback onTap;

  const _RoomCard({required this.room, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Row(
            children: [
              CircleAvatar(
                radius: 29,
                backgroundColor: scheme.primaryContainer,
                child: Icon(Icons.graphic_eq_rounded, color: scheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      room.description.isEmpty
                          ? 'Live Circle'
                          : room.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 10,
                      children: [
                        Text(
                          '${room.speakerCount} speaking',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          '${room.listenerCount} listening',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyRooms extends StatelessWidget {
  final VoidCallback onCreate;

  const _EmptyRooms({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircleAvatar(
              radius: 42,
              child: Icon(Icons.graphic_eq_rounded, size: 42),
            ),
            const SizedBox(height: 22),
            const Text(
              'No live Circles yet',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Start the first conversation '
              'and invite people to join you.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Start a Circle'),
            ),
          ],
        ),
      ),
    );
  }
}
