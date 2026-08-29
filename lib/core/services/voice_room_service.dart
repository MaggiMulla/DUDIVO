import '../models/voice_room.dart';
import '../models/voice_room_speak_request.dart';

String formatCircleJoinTime(DateTime joinedAt, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final difference = current.difference(joinedAt);

  if (difference.isNegative) {
    return 'Joined just now';
  }

  if (difference.inMinutes < 1) {
    return 'Joined just now';
  }

  if (difference.inMinutes < 60) {
    final minutes = difference.inMinutes;
    return 'Joined $minutes ${minutes == 1 ? 'minute' : 'minutes'} ago';
  }

  if (difference.inHours < 24) {
    final hours = difference.inHours;
    return 'Joined $hours ${hours == 1 ? 'hour' : 'hours'} ago';
  }

  if (difference.inDays == 1) {
    return 'Joined yesterday';
  }

  final day = joinedAt.day.toString().padLeft(2, '0');
  final month = joinedAt.month.toString().padLeft(2, '0');
  final year = (joinedAt.year % 100).toString().padLeft(2, '0');

  return 'Joined $day/$month/$year';
}

class VoiceRoomService {
  VoiceRoomService._();

  static final VoiceRoomService instance = VoiceRoomService._();

  final List<VoiceRoom> _rooms = [];
  final Map<String, List<VoiceRoomParticipant>> _participants = {};
  final Map<String, List<VoiceRoomChatMessage>> _messages = {};
  final Map<String, List<VoiceRoomSpeakRequest>> _requests = {};

  List<VoiceRoom> get liveRooms {
    return List.unmodifiable(
      _rooms.where(
        (room) => room.status == VoiceRoomStatus.live,
      ),
    );
  }

  VoiceRoom? find(String roomId) {
    for (final room in _rooms) {
      if (room.id == roomId) {
        return room;
      }
    }

    return null;
  }

  VoiceRoom create({
    required String title,
    required String description,
    required String hostId,
    required String hostName,
    String? topic,
    bool isPrivate = false,
  }) {
    final now = DateTime.now();
    final roomId = 'room-${now.microsecondsSinceEpoch}';

    final room = VoiceRoom(
      id: roomId,
      title: title.trim(),
      description: description.trim(),
      hostId: hostId,
      hostName: hostName,
      topic: topic,
      isPrivate: isPrivate,
      slowChatEnabled: false,
      createdAt: now,
    );

    _rooms.add(room);

    _participants[roomId] = [
      VoiceRoomParticipant(
        userId: hostId,
        name: hostName,
        role: VoiceRoomRole.owner,
        muted: false,
        joinedAt: now,
      ),
    ];

    _messages[roomId] = [];
    _requests[roomId] = [];

    _syncRoomCounts(roomId);

    return room;
  }

  bool joinAsListener({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final room = find(roomId);

    if (room == null || room.status != VoiceRoomStatus.live) {
      return false;
    }

    final list = _participants.putIfAbsent(
      roomId,
      () => <VoiceRoomParticipant>[],
    );

    final existingIndex = list.indexWhere(
      (person) => person.userId == userId,
    );

    if (existingIndex >= 0) {
      return true;
    }

    list.add(
      VoiceRoomParticipant(
        userId: userId,
        name: userName,
        role: VoiceRoomRole.listener,
        joinedAt: DateTime.now(),
      ),
    );

    _syncRoomCounts(roomId);
    return true;
  }

  bool leave({
    required String roomId,
    required String userId,
  }) {
    final room = find(roomId);

    if (room == null) {
      return false;
    }

    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    list.removeWhere(
      (person) => person.userId == userId,
    );

    if (userId == room.hostId) {
      return endRoom(roomId);
    }

    _syncRoomCounts(roomId);
    return true;
  }

  List<VoiceRoomParticipant> participants(String roomId) {
    return List.unmodifiable(
      _participants[roomId] ?? const <VoiceRoomParticipant>[],
    );
  }

  VoiceRoom? room(String roomId) {
    return find(roomId);
  }

  VoiceRoomParticipant? participant(
    String roomId,
    String userId,
  ) {
    final people = _participants[roomId];

    if (people == null) {
      return null;
    }

    for (final person in people) {
      if (person.userId == userId) {
        return person;
      }
    }

    return null;
  }

  bool toggleMute({
    required String roomId,
    required String userId,
  }) {
    final people = _participants[roomId];

    if (people == null) {
      return false;
    }

    final index = people.indexWhere(
      (person) => person.userId == userId,
    );

    if (index < 0) {
      return false;
    }

    final person = people[index];

    if (person.role == VoiceRoomRole.listener) {
      return false;
    }

    people[index] = person.copyWith(
      muted: !person.muted,
    );

    return true;
  }

  bool requestToSpeak({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final room = find(roomId);

    if (room == null || room.status != VoiceRoomStatus.live) {
      return false;
    }

    final person = participant(roomId, userId);

    if (person == null) {
      return false;
    }

    if (person.role != VoiceRoomRole.listener) {
      return false;
    }

    final requests = _requests.putIfAbsent(
      roomId,
      () => <VoiceRoomSpeakRequest>[],
    );

    final existing = requests.any(
      (request) =>
          request.userId == userId &&
          request.status == VoiceRoomSpeakRequestStatus.pending,
    );

    if (existing) {
      return false;
    }

    requests.add(
      VoiceRoomSpeakRequest(
        id: 'request-${DateTime.now().microsecondsSinceEpoch}',
        roomId: roomId,
        userId: userId,
        userName: userName,
        createdAt: DateTime.now(),
      ),
    );

    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere(
      (person) => person.userId == userId,
    );

    if (index < 0) {
      return false;
    }

    list[index] = list[index].copyWith(
      handRaised: true,
    );

    return true;
  }

  List<VoiceRoomSpeakRequest> pendingSpeakRequests(
    String roomId,
  ) {
    return List.unmodifiable(
      (_requests[roomId] ?? const <VoiceRoomSpeakRequest>[]).where(
        (request) =>
            request.status ==
            VoiceRoomSpeakRequestStatus.pending,
      ),
    );
  }

  bool approveSpeaker({
    required String roomId,
    required String userId,
  }) {
    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere(
      (person) => person.userId == userId,
    );

    if (index < 0) {
      return false;
    }

    final person = list[index];

    if (person.role != VoiceRoomRole.listener) {
      return false;
    }

    list[index] = person.copyWith(
      role: VoiceRoomRole.speaker,
      muted: true,
      handRaised: false,
    );

    final requests = _requests[roomId];

    if (requests != null) {
      for (var i = 0; i < requests.length; i++) {
        if (requests[i].userId == userId &&
            requests[i].status ==
                VoiceRoomSpeakRequestStatus.pending) {
          final request = requests[i];

          requests[i] = VoiceRoomSpeakRequest(
            id: request.id,
            roomId: request.roomId,
            userId: request.userId,
            userName: request.userName,
            createdAt: request.createdAt,
            status: VoiceRoomSpeakRequestStatus.approved,
          );
        }
      }
    }

    _syncRoomCounts(roomId);
    return true;
  }

  bool removeParticipant({
    required String roomId,
    required String userId,
  }) {
    final room = find(roomId);

    if (room == null) {
      return false;
    }

    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere(
      (person) => person.userId == userId,
    );

    if (index < 0) {
      return false;
    }

    final person = list[index];

    if (person.role == VoiceRoomRole.owner) {
      return false;
    }

    list.removeAt(index);

    _syncRoomCounts(roomId);

    return true;
  }

  bool removeSpeaker({
    required String roomId,
    required String userId,
  }) {
    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere(
      (person) => person.userId == userId,
    );

    if (index < 0) {
      return false;
    }

    final person = list[index];

    if (person.role == VoiceRoomRole.owner) {
      return false;
    }

    if (person.role == VoiceRoomRole.listener) {
      return false;
    }

    list[index] = person.copyWith(
      role: VoiceRoomRole.listener,
      muted: true,
      handRaised: false,
    );

    _syncRoomCounts(roomId);

    return true;
  }

  bool toggleHand({
    required String roomId,
    required String userId,
  }) {
    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere(
      (person) => person.userId == userId,
    );

    if (index < 0) {
      return false;
    }

    final person = list[index];

    if (person.role != VoiceRoomRole.listener) {
      return false;
    }

    list[index] = person.copyWith(
      handRaised: !person.handRaised,
    );

    return true;
  }

  List<VoiceRoomChatMessage> messages(String roomId) {
    return List.unmodifiable(
      _messages[roomId] ?? const <VoiceRoomChatMessage>[],
    );
  }

  VoiceRoomChatMessage? addMessage({
    required String roomId,
    required String userId,
    required String userName,
    required String text,
  }) {
    if (find(roomId) == null) {
      return null;
    }

    final clean = text.trim();

    if (clean.isEmpty) {
      return null;
    }

    final message = VoiceRoomChatMessage(
      id: 'message-${DateTime.now().microsecondsSinceEpoch}',
      roomId: roomId,
      userId: userId,
      userName: userName,
      text: clean,
      createdAt: DateTime.now(),
    );

    _messages.putIfAbsent(
      roomId,
      () => <VoiceRoomChatMessage>[],
    ).add(message);

    return message;
  }

  bool addReaction({
    required String roomId,
    required String messageId,
    required String userId,
    required String emoji,
  }) {
    final list = _messages[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere(
      (message) => message.id == messageId,
    );

    if (index < 0) {
      return false;
    }

    final message = list[index];

    final reactions = <String, List<String>>{
      for (final entry in message.reactions.entries)
        entry.key: List<String>.from(entry.value),
    };

    final users = reactions.putIfAbsent(
      emoji,
      () => <String>[],
    );

    if (users.contains(userId)) {
      users.remove(userId);
    } else {
      users.add(userId);
    }

    if (users.isEmpty) {
      reactions.remove(emoji);
    }

    list[index] = message.copyWith(
      reactions: reactions,
    );

    return true;
  }

  List<VoiceRoomReaction> reactions(String roomId) {
    final result = <VoiceRoomReaction>[];

    for (final message
        in _messages[roomId] ??
            const <VoiceRoomChatMessage>[]) {
      for (final entry in message.reactions.entries) {
        for (final userId in entry.value) {
          result.add(
            VoiceRoomReaction(
              messageId: message.id,
              userId: userId,
              emoji: entry.key,
            ),
          );
        }
      }
    }

    return List.unmodifiable(result);
  }

  bool endRoom(String roomId) {
    final index = _rooms.indexWhere(
      (room) => room.id == roomId,
    );

    if (index < 0) {
      return false;
    }

    _rooms[index] = _rooms[index].copyWith(
      status: VoiceRoomStatus.ended,
    );

    return true;
  }

  void _syncRoomCounts(String roomId) {
    final roomIndex = _rooms.indexWhere(
      (room) => room.id == roomId,
    );

    if (roomIndex < 0) {
      return;
    }

    final people = _participants[roomId];

    if (people == null) {
      return;
    }

    final room = _rooms[roomIndex];

    final speakers = people
        .where(
          (person) =>
              person.role == VoiceRoomRole.speaker ||
              person.role == VoiceRoomRole.admin ||
              person.role == VoiceRoomRole.owner,
        )
        .map((person) => person.userId)
        .toList();

    final listeners = people
        .where(
          (person) =>
              person.role == VoiceRoomRole.listener,
        )
        .map((person) => person.userId)
        .toList();

    final coHostIds = people
        .where(
          (person) => person.role == VoiceRoomRole.admin,
        )
        .map((person) => person.userId)
        .toList();

    _rooms[roomIndex] = room.copyWith(
      speakerIds: speakers,
      listenerIds: listeners,
      coHostIds: coHostIds,
    );
  }
}
