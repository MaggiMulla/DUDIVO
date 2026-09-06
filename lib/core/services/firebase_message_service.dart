import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/message.dart';
import 'safety_service.dart';

class FirebaseMessageService {
  FirebaseMessageService._();

  static final instance = FirebaseMessageService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  String get currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';

  DatabaseReference _conversationRef(String conversationId) {
    return _database.ref('messages/$conversationId');
  }

  Stream<List<Message>> watchMessages(String conversationId) {
    return _conversationRef(conversationId).onValue.map((event) {
      final value = event.snapshot.value;

      if (value is! Map) {
        return const <Message>[];
      }

      final messages = <Message>[];

      for (final entry in value.entries) {
        final raw = entry.value;

        if (raw is! Map) {
          continue;
        }

        final createdAt =
            DateTime.tryParse(raw['createdAt']?.toString() ?? '') ??
            DateTime.now();

        messages.add(
          Message(
            id: entry.key.toString(),
            conversationId: conversationId,
            senderId: raw['senderId']?.toString() ?? '',
            text: raw['text']?.toString() ?? '',
            createdAt: createdAt,
          ),
        );
      }

      messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));

      return messages;
    });
  }

  Future<void> sendMessage({
    required String conversationId,
    required String toUserId,
    required String text,
  }) async {
    final fromUserId = currentUserId;

    if (fromUserId.isEmpty || text.trim().isEmpty) {
      return;
    }

    final remoteUserId = toUserId.trim();

    if (remoteUserId.isEmpty) {
      throw StateError('A valid recipient is required.');
    }

    if (!SafetyService.instance.canInteract(
      firstUserId: fromUserId,
      secondUserId: remoteUserId,
    )) {
      throw StateError(
        'Messaging is unavailable because one of these users has been blocked.',
      );
    }

    final ref = _conversationRef(conversationId).push();

    await ref.set({
      'senderId': fromUserId,
      'toUserId': toUserId,
      'text': text.trim(),
      'createdAt': DateTime.now().toIso8601String(),
    });
  }
}
