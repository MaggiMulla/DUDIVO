import 'package:hive_flutter/hive_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/app_constants.dart';
import '../models/call_request.dart';
import '../services/auth_service.dart';
import '../services/call_request_service.dart';

import '../models/account.dart';
import '../models/conversation.dart';
import '../models/message.dart';
import '../models/person.dart';
import '../models/user_profile.dart';
import '../models/profile_settings.dart';
import '../models/echo.dart';
import '../models/match_request.dart';
import '../models/match_result.dart';
import '../models/report.dart';
import '../models/violation.dart';
import '../models/user_role.dart';
import '../models/appeal.dart';
import '../models/dudie.dart';
import '../models/system_profile.dart';
import '../models/dudie_topic.dart';
import '../models/community_topic.dart';
import '../models/community_comment.dart';
import '../models/community_reaction.dart';
import '../models/system_conversation.dart';
import '../models/dudie_message.dart';
import '../models/user_badge.dart';
import '../services/session_service.dart';
import '../services/coin_service.dart';
import '../services/favourite_service.dart';
import '../services/voice_room_service.dart';
import '../services/profile_service.dart';
import '../models/voice_room.dart';

class AppRepository {
  List<UserBadge> get userBadges => List.unmodifiable(_userBadges);

  AppRepository._();

  static final instance = AppRepository._();

  static String get currentUserId {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('DUDIVO user is not authenticated.');
    }
    return user.uid;
  }

  late Box _box;

  Account? _account;

  UserProfile? _profile;

  ProfileSettings _profileSettings = const ProfileSettings();

  final List<Echo> _echoes = [];

  final List<CommunityTopic> _communityTopics = [];

  final List<CommunityComment> _communityComments = [];

  final List<CommunityReaction> _communityReactions = [];

  final Map<String, String> _spotlightVoiceRooms = <String, String>{};

  final Set<String> _hiddenCommunityTopics = <String>{};
  final Set<String> _mutedCommunityTopics = <String>{};

  List<VoiceRoom> get liveRoomsSnapshot => VoiceRoomService.instance.liveRooms;

  Stream<List<VoiceRoom>> get voiceRoomsStream =>
      VoiceRoomService.instance.roomsStream;

  Future<void> startVoiceRooms() async {
    await VoiceRoomService.instance.start();
  }

  Future<void> refreshCommunityFeed() async {
    _loadCommunity();
    _loadCommunityComments();
    _loadCommunityReactions();
    _loadSpotlightVoiceRooms();
  }

  Person? personForUserId(String userId) {
    final people = discoverUsers;
    for (final person in people) {
      if (person.id == userId) return person;
    }

    return null;
  }

  final List<Report> _reports = [];

  final List<Violation> _violations = [];

  final List<Appeal> _appeals = [];

  final List<DudieMessage> _dudieMessages = [];

  List<DudieMessage> get dudieMessages => List.unmodifiable(_dudieMessages);

  final List<UserBadge> _userBadges = [];

  final List<DudieTopic> _dudieTopics = [];

  final List<SystemConversation> _systemConversations = [];

  UserRole _userRole = UserRole.user;

  bool _isBanned = false;

  bool _isMatching = false;

  final List<Person> _people = const [
    Person(
      id: 'riya',
      profileCode: 'A7kP29mQ4X8B',
      username: '@riya',
      name: 'Riya',
      status: 'Online',
      bio: 'Love music, movies and conversations.',
      interests: ['Music', 'Movies'],
    ),

    Person(
      id: 'arjun',
      profileCode: 'K4vN8xT2P6Qa',
      username: '@arjun',
      name: 'Arjun',
      status: 'Available',
      bio: 'Always up for a random conversation.',
      interests: ['Gaming', 'Travel'],
    ),

    Person(
      id: 'ananya',
      profileCode: 'M9rC3Wq7L2Yp',
      username: '@ananya',
      name: 'Ananya',
      status: 'Online',
      bio: 'Books and art lover.',
      interests: ['Books', 'Art'],
    ),
  ];

  Future<void> initialize() async {
    _box = Hive.box(AppConstants.boxName);
    _loadAccount();
    await _loadProfileSettings();
    _loadEchoes();
    _loadCommunity();
    _loadCommunityComments();
    _loadCommunityReactions();
    _loadSpotlightVoiceRooms();
    _loadCommunityVisibility();
    await _loadDudieMessages();
    await createDudieConversation();
  }

  Future<void> _loadDudieMessages() async {
    final raw = _box.get('dudie_messages', defaultValue: []);

    _dudieMessages.clear();

    for (final e in raw) {
      _dudieMessages.add(
        DudieMessage(
          id: e['id'],
          conversationId: e['conversationId'],
          text: e['text'],
          createdAt: DateTime.parse(e['createdAt']),
        ),
      );
    }
  }

  void _loadEchoes() {
    final raw = _box.get('echoes', defaultValue: []);

    _echoes.clear();

    for (final e in raw) {
      _echoes.add(
        Echo(
          id: e['id'],

          fromUserId: e['fromUserId'],

          toUserId: e['toUserId'],

          createdAt: DateTime.parse(e['createdAt']),
        ),
      );
    }
  }

  void _loadCommunity() {
    final raw = _box.get('communityTopics', defaultValue: []);

    _communityTopics.clear();

    if (raw is! List) {
      return;
    }

    for (final value in raw) {
      if (value is! Map) continue;

      final created =
          DateTime.tryParse('${value['createdAt']}') ?? DateTime.now();

      final restrictionValue = '${value['commentRestriction'] ?? 'everyone'}';

      final restriction = switch (restrictionValue) {
        'favourites' => CommentRestriction.favourites,
        'favOf' => CommentRestriction.favOf,
        'specificPeople' => CommentRestriction.specificPeople,
        _ => CommentRestriction.everyone,
      };

      final rawAllowed = value['allowedCommenterIds'];

      final allowedIds = rawAllowed is List
          ? rawAllowed
                .map((item) => item.toString())
                .where((item) => item.trim().isNotEmpty)
                .toSet()
                .toList()
          : <String>[];

      _communityTopics.add(
        CommunityTopic(
          id: '${value['id']}',
          creatorId: '${value['creatorId']}',
          title: '${value['title'] ?? 'Conversation'}',
          content: '${value['content'] ?? ''}',
          createdAt: created,
          likes: value['likes'] is int ? value['likes'] as int : 0,
          comments: value['comments'] is int ? value['comments'] as int : 0,
          voicePath: value['voicePath']?.toString(),
          isVoiceRoom: value['isCircle'] == true,
          voiceRoomId: value['circleId']?.toString(),
          isSpotlight: value['isSpotlight'] == true,
          promotedBy: value['promotedBy']?.toString(),
          commentsDisabled: value['commentsDisabled'] == true,
          shareCode: value['shareCode']?.toString(),
          commentRestriction: restriction,
          allowedCommenterIds: List.unmodifiable(allowedIds),
        ),
      );
    }

    _communityTopics.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  void _loadCommunityComments() {
    final raw = _box.get('communityComments', defaultValue: []);

    _communityComments.clear();

    if (raw is! List) {
      return;
    }

    for (final value in raw) {
      if (value is! Map) continue;

      _communityComments.add(
        CommunityComment(
          id: '${value['id']}',
          topicId: '${value['topicId']}',
          userId: '${value['userId']}',
          text: '${value['text'] ?? ''}',
          createdAt:
              DateTime.tryParse('${value['createdAt']}') ?? DateTime.now(),
          voicePath: value['voicePath']?.toString(),
          parentId: value['parentId']?.toString(),
        ),
      );
    }
  }

  void _loadCommunityReactions() {
    final raw = _box.get('communityReactions', defaultValue: []);

    _communityReactions.clear();

    for (final r in raw) {
      _communityReactions.add(
        CommunityReaction(
          id: r['id'],
          topicId: r['topicId'],
          userId: r['userId'],
          reaction: r['reaction'],
          commentId: r['commentId']?.toString(),
        ),
      );
    }
  }

  void _loadCommunityVisibility() {
    _hiddenCommunityTopics
      ..clear()
      ..addAll(
        List<String>.from(
          _box.get('hiddenCommunityTopics', defaultValue: const <dynamic>[]),
        ),
      );

    _mutedCommunityTopics
      ..clear()
      ..addAll(
        List<String>.from(
          _box.get('mutedCommunityTopics', defaultValue: const <dynamic>[]),
        ),
      );
  }

  Future<void> _saveCommunityVisibility() async {
    await _box.put('hiddenCommunityTopics', _hiddenCommunityTopics.toList());

    await _box.put('mutedCommunityTopics', _mutedCommunityTopics.toList());
  }

  void _loadSpotlightVoiceRooms() {
    final raw = _box.get(
      'dudivoSpotlightCircles',
      defaultValue: const <dynamic>[],
    );

    _spotlightVoiceRooms.clear();

    if (raw is! List) {
      return;
    }

    for (final value in raw) {
      if (value is Map) {
        final roomId = value['roomId']?.toString();
        final promoterId = value['promotedBy']?.toString();

        if (roomId != null &&
            roomId.isNotEmpty &&
            promoterId != null &&
            promoterId.isNotEmpty) {
          _spotlightVoiceRooms[roomId] = promoterId;
        }
      }
    }
  }

  Future<void> _saveSpotlightVoiceRooms() async {
    await _box.put(
      'dudivoSpotlightCircles',
      _spotlightVoiceRooms.entries
          .map((entry) => {'roomId': entry.key, 'promotedBy': entry.value})
          .toList(),
    );
  }

  void _loadAccount() {
    final data = _box.get('account');

    if (data == null) {
      _account = null;
      _profile = null;
      return;
    }

    _account = Account(
      id: data['id'],
      phoneNumber: data['phoneNumber'] ?? '',
      name: data['name'],
      username: data['username'],
      profileCode: data['profileCode'],
      bio: data['bio'],
      profileImagePath: data['profileImagePath'],
      isLoggedIn: true,
    );

    _loadProfile();
  }

  void _loadProfile() {
    final data = _box.get('profile');

    if (data == null) {
      _profile = null;
      return;
    }

    _profile = UserProfile(
      id: data['id'] ?? _account?.id ?? currentUserId,
      name: data['name'] ?? _account?.name ?? 'User',
      username: data['username'] ?? _account?.username ?? '',
      bio: data['bio'] ?? _account?.bio ?? '',
      profileCode: data['profileCode'] ?? _account?.profileCode ?? '',
      profileImagePath: data['profileImagePath'] ?? _account?.profileImagePath,
      interests: List<String>.from(data['interests'] ?? const <String>[]),
      echoCount: data['echoCount'] ?? 0,
      isOnline: data['isOnline'] ?? false,
      lastActive: data['lastActive'] != null
          ? DateTime.tryParse(data['lastActive'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Account? get currentAccount => _account;

  UserProfile? get currentProfile => _profile;

  Future<void> saveProfile(UserProfile profile) async {
    await ProfileService.instance.saveProfile(profile);
    _profile = profile;
    if (_account != null && _account!.id == profile.id) {
      _account = Account(
        id: _account!.id,
        phoneNumber: _account!.phoneNumber,
        name: profile.displayName,
        username: profile.username ?? '',
        profileCode: profile.profileCode,
        bio: profile.bio ?? '',
        profileImagePath: profile.profileImagePath,
        isLoggedIn: true,
      );
    }
    await _saveAccountAndProfile();
  }

  ProfileSettings get profileSettings => _profileSettings;

  bool get isLoggedIn => _account?.isLoggedIn == true;

  String _generateProfileCode() {
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();

    final value = timestamp.substring(timestamp.length - 10);

    return value.padLeft(10, '0');
  }

  Future<void> logIn({
    required String phoneNumber,
    required String name,
    required String username,
    required String bio,
    int? age,
    String? gender,
  }) async {
    final authenticatedPhoneNumber = phoneNumber.trim().isNotEmpty
        ? phoneNumber.trim()
        : (FirebaseAuth.instance.currentUser?.phoneNumber ?? '');

    final account = Account(
      id: currentUserId,
      phoneNumber: authenticatedPhoneNumber,
      name: name,
      username: username,
      profileCode: _generateProfileCode(),
      bio: bio,
      profileImagePath: null,
      isLoggedIn: true,
    );

    _account = account;

    _profile = UserProfile(
      id: account.id,
      name: account.name,
      username: account.username,
      bio: account.bio,
      age: age,
      gender: gender,
      profileCode: account.profileCode,
      profileImagePath: account.profileImagePath,
      interests: const [],
      echoCount: 0,
      isOnline: true,
      lastActive: DateTime.now(),
    );

    await _saveAccountAndProfile();
  }

  Future<void> _saveAccountAndProfile() async {
    if (_account == null) {
      return;
    }

    await _box.put('account', {
      'id': _account!.id,
      'phoneNumber': _account!.phoneNumber,
      'name': _account!.name,
      'username': _account!.username,
      'profileCode': _account!.profileCode,
      'bio': _account!.bio,
      'profileImagePath': _account!.profileImagePath,
    });

    if (_profile != null) {
      await _box.put('profile', {
        'id': _profile!.id,
        'name': _profile!.name,
        'displayName': _profile!.displayName,
        'username': _profile!.username,
        'bio': _profile!.bio,
        'age': _profile!.age,
        'gender': _profile!.gender,
        'profileCode': _profile!.profileCode,
        'profileImagePath': _profile!.profileImagePath,
        'avatarUrl': _profile!.avatarUrl,
        'interests': _profile!.interests,
        'echoCount': _profile!.echoCount,
        'isOnline': _profile!.isOnline,
        'online': _profile!.online,
        'availableForCalls': _profile!.availableForCalls,
        'premium': _profile!.premium,
        'rating': _profile!.rating,
        'badges': _profile!.badges,
        'lastActive': _profile!.lastActive.toIso8601String(),
        'createdAt': _profile!.createdAt?.millisecondsSinceEpoch,
        'updatedAt': _profile!.updatedAt?.millisecondsSinceEpoch,
      });
    }
  }

  Future<void> logoutAllDevices() async {
    await AuthService.instance.logoutAllDevices();

    _account = null;
    _profile = null;

    await _box.delete('account');
    await _box.delete('profile');

    await SessionService.logout();
  }

  Future<void> logOut() async {
    _account = null;
    _profile = null;

    await _box.delete('account');
    await _box.delete('profile');

    await SessionService.logout();
    await AuthService.instance.signOut();
  }

  Future<void> updateAccount({
    required String name,
    required String username,
    required String bio,
  }) async {
    if (_account == null) {
      return;
    }

    _account = _account!.copyWith(
      name: name,
      username: username,
      bio: bio,
      profileCode: _account!.profileCode,
      isLoggedIn: true,
    );

    if (_profile != null) {
      _profile = _profile!.copyWith(name: name, username: username, bio: bio);
    }

    await _box.put('account', {
      'id': _account!.id,
      'phoneNumber': _account!.phoneNumber,
      'name': _account!.name,
      'username': _account!.username,
      'profileCode': _account!.profileCode,
      'bio': _account!.bio,
      'profileImagePath': _account!.profileImagePath,
    });

    if (_profile != null) {
      await _box.put('profile', {
        'id': _profile!.id,
        'name': _profile!.name,
        'username': _profile!.username,
        'bio': _profile!.bio,
        'profileCode': _profile!.profileCode,
        'profileImagePath': _profile!.profileImagePath,
        'interests': _profile!.interests,
        'echoCount': _profile!.echoCount,
        'isOnline': _profile!.isOnline,
        'lastActive': _profile!.lastActive.toIso8601String(),
      });
    }
  }

  // ==========================================================
  // CALL REQUESTS
  // ==========================================================

  List<CallRequest> get callRequests {
    final raw = _box.get('callRequests', defaultValue: const <dynamic>[]);

    if (raw is! List) {
      return const <CallRequest>[];
    }

    return raw
        .whereType<Map>()
        .map((item) => CallRequest.fromMap(item))
        .where((request) => request.id.isNotEmpty)
        .toList();
  }

  List<CallRequest> get incomingCallRequests {
    return callRequests.where((request) {
      return request.toUserId == AppRepository.currentUserId &&
          request.status == CallRequestStatus.pending;
    }).toList();
  }

  List<CallRequest> get outgoingCallRequests {
    return callRequests.where((request) {
      return request.fromUserId == AppRepository.currentUserId;
    }).toList();
  }

  Future<CallRequest> sendCallRequest(Person person) async {
    final account = _account;

    if (account == null) {
      throw StateError('You must be logged in to send a call request.');
    }

    if (person.id == AppRepository.currentUserId) {
      throw StateError('You cannot call yourself.');
    }

    if (!person.availableForCalls) {
      throw StateError(
        '${person.name} is not available for voice calls right now.',
      );
    }

    final existing = callRequests.where((request) {
      return request.fromUserId == AppRepository.currentUserId &&
          request.toUserId == person.id &&
          request.status == CallRequestStatus.pending;
    }).toList();

    if (existing.isNotEmpty) {
      return existing.first;
    }

    final now = DateTime.now();

    final request = CallRequest(
      id: '${AppRepository.currentUserId}_${person.id}_${now.microsecondsSinceEpoch}',
      fromUserId: AppRepository.currentUserId,
      fromName: account.name,
      fromUsername: account.username,
      toUserId: person.id,
      toName: person.name,
      toUsername: person.username,
      createdAt: now,
      status: CallRequestStatus.pending,
    );

    final updated = [...callRequests, request];

    await _box.put(
      'callRequests',
      updated.map((item) => item.toMap()).toList(),
    );

    // Firebase is the cross-device source of truth.
    // Hive remains a lightweight local cache.
    await CallRequestService.instance.publish(request);

    return request;
  }

  Future<bool> updateCallRequestStatus(
    String requestId,
    CallRequestStatus status,
  ) async {
    // Firebase is the source of truth for cross-device call transitions.
    // Do not update the local cache until the atomic remote transition wins.
    final updatedRemotely = await CallRequestService.instance.updateStatus(
      requestId,
      status,
    );

    if (!updatedRemotely) {
      return false;
    }

    final updated = callRequests.map((request) {
      if (request.id == requestId) {
        return request.copyWith(status: status);
      }

      return request;
    }).toList();

    await _box.put(
      'callRequests',
      updated.map((item) => item.toMap()).toList(),
    );

    return true;
  }

  Future<bool> acceptCallRequest(String requestId) {
    return updateCallRequestStatus(requestId, CallRequestStatus.accepted);
  }

  Future<bool> declineCallRequest(String requestId) {
    return updateCallRequestStatus(requestId, CallRequestStatus.declined);
  }

  List<Person> getPeople() => List.unmodifiable(_people);

  Person? findPersonByProfileCode(String profileCode) {
    final code = profileCode.trim().toLowerCase();

    if (code.isEmpty) {
      return null;
    }

    for (final person in _people) {
      if (person.profileCode.toLowerCase() == code) {
        return person;
      }
    }

    return null;
  }

  List<Person> searchPeople(String query) {
    final q = query.trim().toLowerCase();

    if (q.isEmpty) {
      return List.unmodifiable(_people);
    }

    return _people.where((person) {
      return person.name.toLowerCase().contains(q) ||
          person.username.toLowerCase().contains(q) ||
          person.profileCode.toLowerCase().contains(q);
    }).toList();
  }

  List<Person> get discoverUsers {
    return getPeople();
  }

  List<Echo> get echoes => List.unmodifiable(_echoes);

  List<Conversation> getConversations() {
    final raw = _box.get('conversations', defaultValue: []);

    final list = (raw as List)
        .map(
          (e) => Conversation(
            id: e['id'],
            personId: e['personId'],
            personName: e['personName'],
            lastMessage: e['lastMessage'],
            updatedAt: DateTime.parse(e['updatedAt']),
            unreadCount: e['unreadCount'],
          ),
        )
        .toList();

    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    return list;
  }

  Future<void> _saveConversations(List<Conversation> list) async {
    await _box.put(
      'conversations',
      list
          .map(
            (e) => {
              'id': e.id,
              'personId': e.personId,
              'personName': e.personName,
              'lastMessage': e.lastMessage,
              'updatedAt': e.updatedAt.toIso8601String(),
              'unreadCount': e.unreadCount,
            },
          )
          .toList(),
    );
  }

  Conversation createConversation(Person person) {
    final list = getConversations();

    final existing = list.where((e) => e.personId == person.id);

    if (existing.isNotEmpty) {
      return existing.first;
    }

    final c = Conversation(
      id: 'conversation-${person.id}',
      personId: person.id,
      personName: person.name,
      lastMessage: '',
      updatedAt: DateTime.now(),
      unreadCount: 0,
    );

    list.add(c);

    _saveConversations(list);

    return c;
  }

  List<Message> getMessages(String id) {
    final raw = _box.get('messages_$id', defaultValue: []);

    return (raw as List)
        .map(
          (e) => Message(
            id: e['id'],
            conversationId: e['conversationId'],
            senderId: e['senderId'],
            text: e['text'],
            createdAt: DateTime.parse(e['createdAt']),
          ),
        )
        .toList();
  }

  Future<Message> sendMessage({
    required String conversationId,
    required String text,
  }) async {
    final message = Message(
      id: 'message-${DateTime.now().millisecondsSinceEpoch}',
      conversationId: conversationId,
      senderId: currentUserId,
      text: text,
      createdAt: DateTime.now(),
    );

    final messages = getMessages(conversationId);

    messages.add(message);

    await _box.put(
      'messages_$conversationId',
      messages
          .map(
            (e) => {
              'id': e.id,
              'conversationId': e.conversationId,
              'senderId': e.senderId,
              'text': e.text,
              'createdAt': e.createdAt.toIso8601String(),
            },
          )
          .toList(),
    );

    final conversations = getConversations();

    final index = conversations.indexWhere((e) => e.id == conversationId);

    if (index != -1) {
      final old = conversations[index];

      conversations[index] = Conversation(
        id: old.id,
        personId: old.personId,
        personName: old.personName,
        lastMessage: text,
        updatedAt: DateTime.now(),
        unreadCount: old.unreadCount,
      );

      await _saveConversations(conversations);
    }

    return message;
  }

  Future<void> updateProfile({
    required String bio,

    required List<String> interests,
  }) async {
    if (_profile == null) return;

    _profile = _profile!.copyWith(
      bio: bio,

      interests: interests,

      lastActive: DateTime.now(),
    );

    await _box.put('profile', {
      'id': _profile!.id,

      'name': _profile!.name,

      'username': _profile!.username,

      'bio': _profile!.bio,

      'profileCode': _profile!.profileCode,

      'interests': _profile!.interests,

      'echoCount': _profile!.echoCount,

      'lastActive': _profile!.lastActive.toIso8601String(),
    });
  }

  Future<void> updateActivity() async {
    if (_profile == null) return;

    _profile = _profile!.copyWith(isOnline: true, lastActive: DateTime.now());
  }

  Future<void> setOffline() async {
    if (_profile == null) return;

    _profile = _profile!.copyWith(isOnline: false, lastActive: DateTime.now());
  }

  Future<void> updateProfileSettings({
    bool? discoverable,

    bool? allowEcho,

    bool? showOnlineStatus,

    bool? showBadges,
  }) async {
    _profileSettings = _profileSettings.copyWith(
      discoverable: discoverable,

      allowEcho: allowEcho,

      showOnlineStatus: showOnlineStatus,

      showBadges: showBadges,
    );

    await saveProfileSettings();
  }

  List<CommunityTopic> get communityTopics => List.unmodifiable(
    _communityTopics.where((topic) => !isCommunityTopicHidden(topic.id)),
  );

  Future<void> _saveCommunity() async {
    await _box.put(
      'communityTopics',
      _communityTopics
          .map(
            (t) => {
              'id': t.id,
              'creatorId': t.creatorId,
              'title': t.title,
              'content': t.content,
              'createdAt': t.createdAt.toIso8601String(),
              'likes': t.likes,
              'comments': t.comments,
              'voicePath': t.voicePath,
              'isCircle': t.isVoiceRoom,
              'circleId': t.voiceRoomId,
              'isSpotlight': t.isSpotlight,
              'promotedBy': t.promotedBy,
              'commentsDisabled': t.commentsDisabled,
              'shareCode': t.shareCode,
              'commentRestriction': t.commentRestriction.name,
              'allowedCommenterIds': t.allowedCommenterIds,
            },
          )
          .toList(),
    );
  }

  String _communityTopicShareCode(String id) {
    final normalized = id.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();

    final source = normalized.isEmpty
        ? DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase()
        : normalized;

    final mixed =
        '$source'
        'DUDIVO'
        '$source';

    return mixed
        .replaceAll(RegExp(r'[^A-Z0-9]'), '')
        .substring(
          0,
          mixed.replaceAll(RegExp(r'[^A-Z0-9]'), '').length >= 10
              ? 10
              : mixed.replaceAll(RegExp(r'[^A-Z0-9]'), '').length,
        )
        .padRight(10, 'X');
  }

  Future<void> createCommunityTopic({
    required String title,
    required String content,
    String? voicePath,
  }) async {
    final id = DateTime.now().microsecondsSinceEpoch.toString();

    final topic = CommunityTopic(
      id: id,
      creatorId: currentUserId,
      shareCode: _communityTopicShareCode(id),
      title: title.trim().isEmpty ? 'Conversation' : title.trim(),
      content: content.trim(),
      createdAt: DateTime.now(),
      voicePath: voicePath,
    );

    _communityTopics.insert(0, topic);
    await _saveCommunity();
  }

  CommunityTopic? findCommunityTopicByShareCode(String code) {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) return null;

    for (final topic in _communityTopics) {
      final stored = topic.shareCode?.trim().toUpperCase();
      final generated = _communityTopicShareCode(topic.id).toUpperCase();

      if (stored == normalized || generated == normalized) {
        return topic;
      }
    }

    return null;
  }

  Future<void> updateCommunityTopic({
    required String topicId,
    required String title,
    required String content,
  }) async {
    final index = _communityTopics.indexWhere((item) => item.id == topicId);

    if (index < 0) return;
    if (_communityTopics[index].creatorId != currentUserId) return;

    _communityTopics[index] = _communityTopics[index].copyWith(
      title: title.trim().isEmpty ? 'Conversation' : title.trim(),
      content: content.trim(),
    );

    await _saveCommunity();
  }

  Future<void> deleteCommunityTopic(String topicId) async {
    final index = _communityTopics.indexWhere((item) => item.id == topicId);

    if (index < 0) return;
    if (_communityTopics[index].creatorId != currentUserId) return;

    _communityTopics.removeAt(index);
    _communityComments.removeWhere((comment) => comment.topicId == topicId);

    await _saveCommunity();
    await _saveCommunityComments();
  }

  Future<bool> canCurrentUserComment(String topicId) async {
    final index = _communityTopics.indexWhere((item) => item.id == topicId);

    if (index < 0) return false;

    final topic = _communityTopics[index];

    if (topic.commentsDisabled) {
      return false;
    }

    if (topic.creatorId == currentUserId) {
      return true;
    }

    switch (topic.commentRestriction) {
      case CommentRestriction.everyone:
        return true;

      case CommentRestriction.specificPeople:
        return topic.allowedCommenterIds.contains(currentUserId);

      case CommentRestriction.favourites:
        return FavouriteService.isFavourite(topic.creatorId, currentUserId);

      case CommentRestriction.favOf:
        return FavouriteService.isFavOf(topic.creatorId, currentUserId);
    }
  }

  Future<bool> addCommunityComment({
    required String topicId,
    required String text,
    String? voicePath,
    String? parentId,
  }) async {
    final allowed = await canCurrentUserComment(topicId);

    if (!allowed) {
      return false;
    }

    final comment = CommunityComment(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      topicId: topicId,
      userId: currentUserId,
      text: text.trim(),
      createdAt: DateTime.now(),
      voicePath: voicePath,
      parentId: parentId,
    );

    _communityComments.add(comment);

    final index = _communityTopics.indexWhere((item) => item.id == topicId);

    if (index >= 0) {
      _communityTopics[index] = _communityTopics[index].copyWith(
        comments: _communityComments
            .where((item) => item.topicId == topicId)
            .length,
      );

      await _saveCommunity();
    }

    await _saveCommunityComments();

    return true;
  }

  Future<void> deleteCommunityComment(String commentId) async {
    final index = _communityComments.indexWhere(
      (comment) => comment.id == commentId,
    );

    if (index < 0) return;

    if (_communityComments[index].userId != currentUserId) {
      return;
    }

    final topicId = _communityComments[index].topicId;

    _communityComments.removeAt(index);

    final topicIndex = _communityTopics.indexWhere(
      (topic) => topic.id == topicId,
    );

    if (topicIndex >= 0) {
      _communityTopics[topicIndex] = _communityTopics[topicIndex].copyWith(
        comments: _communityComments
            .where((comment) => comment.topicId == topicId)
            .length,
      );

      await _saveCommunity();
    }

    await _saveCommunityComments();
  }

  Future<void> updateCommunityComment(String commentId, String text) async {
    final index = _communityComments.indexWhere((item) => item.id == commentId);
    if (index < 0 || _communityComments[index].userId != currentUserId) return;
    final value = text.trim();
    if (value.isEmpty) return;
    final old = _communityComments[index];
    _communityComments[index] = CommunityComment(
      id: old.id,
      topicId: old.topicId,
      userId: old.userId,
      text: value,
      createdAt: old.createdAt,
      voicePath: old.voicePath,
      parentId: old.parentId,
    );
    await _saveCommunityComments();
  }

  List<CommunityComment> getCommentsForTopic(String topicId) {
    return _communityComments
        .where((comment) => comment.topicId == topicId)
        .toList();
  }

  Future<void> _saveCommunityComments() async {
    await _box.put(
      'communityComments',
      _communityComments
          .map(
            (c) => {
              'id': c.id,
              'topicId': c.topicId,
              'userId': c.userId,
              'text': c.text,
              'createdAt': c.createdAt.toIso8601String(),
              'voicePath': c.voicePath,
              'parentId': c.parentId,
            },
          )
          .toList(),
    );
  }

  Future<void> _saveCommunityReactions() async {
    await _box.put(
      'communityReactions',
      _communityReactions
          .map(
            (r) => {
              'id': r.id,
              'topicId': r.topicId,
              'userId': r.userId,
              'reaction': r.reaction,
              'commentId': r.commentId,
            },
          )
          .toList(),
    );
  }

  Future<void> toggleCommunityReaction({
    required String topicId,
    required String reaction,
  }) async {
    await toggleCommentOrTopicReaction(topicId: topicId, reaction: reaction);
  }

  Future<void> toggleCommentOrTopicReaction({
    required String topicId,
    required String reaction,
    String? commentId,
  }) async {
    final existing = _communityReactions.where(
      (item) =>
          item.topicId == topicId &&
          item.userId == currentUserId &&
          item.reaction == reaction &&
          item.commentId == commentId,
    );

    if (existing.isNotEmpty) {
      _communityReactions.remove(existing.first);
    } else {
      _communityReactions.add(
        CommunityReaction(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          topicId: topicId,
          userId: currentUserId,
          reaction: reaction,
          commentId: commentId,
        ),
      );
    }

    if (commentId == null) {
      final index = _communityTopics.indexWhere((item) => item.id == topicId);

      if (index >= 0) {
        _communityTopics[index] = _communityTopics[index].copyWith(
          likes: getReactionCount(topicId, reaction),
        );

        await _saveCommunity();
      }
    }

    await _saveCommunityReactions();
  }

  int getReactionCount(String topicId, String reaction, {String? commentId}) {
    return _communityReactions
        .where(
          (item) =>
              item.topicId == topicId &&
              item.reaction == reaction &&
              item.commentId == commentId,
        )
        .length;
  }

  int getReactionTotal(String topicId, {String? commentId}) {
    return _communityReactions
        .where((item) => item.topicId == topicId && item.commentId == commentId)
        .length;
  }

  String? getCurrentCommunityReaction(String topicId, {String? commentId}) {
    for (final item in _communityReactions) {
      if (item.topicId == topicId &&
          item.commentId == commentId &&
          item.userId == currentUserId) {
        return item.reaction;
      }
    }
    return null;
  }

  Future<void> setCommunityCommentReaction({
    required String topicId,
    required String commentId,
    required String reaction,
  }) async {
    final value = reaction.trim();
    if (value.isEmpty) return;

    final existing = _communityReactions
        .where(
          (item) =>
              item.topicId == topicId &&
              item.commentId == commentId &&
              item.userId == currentUserId,
        )
        .toList();
    final same = existing.where((item) => item.reaction == value).toList();

    if (same.isNotEmpty) {
      _communityReactions.remove(same.first);
    } else {
      _communityReactions.removeWhere(
        (item) =>
            item.topicId == topicId &&
            item.commentId == commentId &&
            item.userId == currentUserId,
      );
      _communityReactions.add(
        CommunityReaction(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          topicId: topicId,
          userId: currentUserId,
          reaction: value,
          commentId: commentId,
        ),
      );
    }
    await _saveCommunityReactions();
  }

  /// All unique reaction types used on a topic.
  ///
  /// There is intentionally no four-type limit here. The Home feed only
  /// limits the compact visual presentation.
  List<String> getCommunityReactionTypes(String topicId) {
    final types = <String>{};

    for (final item in _communityReactions) {
      if (item.topicId == topicId &&
          item.commentId == null &&
          item.reaction.trim().isNotEmpty) {
        types.add(item.reaction);
      }
    }

    final result = types.toList();

    // Most-used reaction types appear first in the compact feed.
    result.sort((a, b) {
      final countDifference = getReactionCount(
        topicId,
        b,
      ).compareTo(getReactionCount(topicId, a));

      if (countDifference != 0) {
        return countDifference;
      }

      return a.compareTo(b);
    });

    return result;
  }

  /// All users who used one particular reaction on a topic.
  List<CommunityReaction> getCommunityReactionsForType(
    String topicId,
    String reaction,
  ) {
    return _communityReactions
        .where(
          (item) =>
              item.topicId == topicId &&
              item.commentId == null &&
              item.reaction == reaction,
        )
        .toList();
  }

  /// All topic reactions, with every individual user's reaction preserved.
  List<CommunityReaction> getCommunityReactionsForTopic(String topicId) {
    return _communityReactions
        .where((item) => item.topicId == topicId && item.commentId == null)
        .toList();
  }

  /// The reaction currently selected by the signed-in user.
  // Reaction selected by the current user for a topic or comment.

  /// Selects a reaction.
  ///
  /// A user has one active reaction per topic. Selecting another emoji
  /// replaces the previous one. Selecting the same emoji again removes it.
  Future<void> setCommunityReaction({
    required String topicId,
    required String reaction,
  }) async {
    final value = reaction.trim();

    if (value.isEmpty) {
      return;
    }

    final existing = _communityReactions
        .where(
          (item) =>
              item.topicId == topicId &&
              item.commentId == null &&
              item.userId == currentUserId,
        )
        .toList();

    final same = existing.where((item) => item.reaction == value).toList();

    if (same.isNotEmpty) {
      _communityReactions.remove(same.first);
    } else {
      _communityReactions.removeWhere(
        (item) =>
            item.topicId == topicId &&
            item.commentId == null &&
            item.userId == currentUserId,
      );

      _communityReactions.add(
        CommunityReaction(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          topicId: topicId,
          userId: currentUserId,
          reaction: value,
          commentId: null,
        ),
      );
    }

    await _saveCommunityReactions();
  }

  bool hasCommunityReaction(
    String topicId,
    String reaction, {
    String? commentId,
  }) {
    return _communityReactions.any(
      (item) =>
          item.topicId == topicId &&
          item.userId == currentUserId &&
          item.reaction == reaction &&
          item.commentId == commentId,
    );
  }

  Future<void> setCommunityCommentRestriction(
    String topicId,
    CommentRestriction restriction, {
    List<String> allowedCommenterIds = const <String>[],
  }) async {
    final index = _communityTopics.indexWhere((item) => item.id == topicId);

    if (index < 0) return;

    if (_communityTopics[index].creatorId != currentUserId) {
      return;
    }

    final cleanedIds = allowedCommenterIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty && id != currentUserId)
        .toSet()
        .toList();

    _communityTopics[index] = _communityTopics[index].copyWith(
      commentsDisabled: false,
      commentRestriction: restriction,
      allowedCommenterIds: cleanedIds,
    );

    await _saveCommunity();
  }

  Future<void> hideCommunityTopic(String topicId) async {
    _hiddenCommunityTopics.add(topicId);
    await _saveCommunityVisibility();
  }

  List<CommunityTopic> get mutedCommunityTopics {
    final mutedIds = _mutedCommunityTopics;
    return List.unmodifiable(
      _communityTopics.where((topic) => mutedIds.contains(topic.id)),
    );
  }

  Future<void> unmuteCommunityTopic(String topicId) async {
    if (_mutedCommunityTopics.remove(topicId)) {
      await _saveCommunityVisibility();
    }
  }

  Future<void> muteCommunityTopic(String topicId) async {
    _mutedCommunityTopics.add(topicId);
    await _saveCommunityVisibility();
  }

  bool isCommunityTopicHidden(String topicId) {
    return _hiddenCommunityTopics.contains(topicId) ||
        _mutedCommunityTopics.contains(topicId);
  }

  bool isVoiceRoomSpotlighted(String roomId) =>
      _spotlightVoiceRooms.containsKey(roomId);

  Future<bool> promoteCommunityTopic({
    required String topicId,
    int cost = 50,
  }) async {
    final index = _communityTopics.indexWhere((item) => item.id == topicId);

    if (index < 0 || cost <= 0) return false;

    if (_communityTopics[index].isSpotlight) {
      return false;
    }

    if (!CoinService.spend(cost)) {
      return false;
    }

    _communityTopics[index] = _communityTopics[index].copyWith(
      isSpotlight: true,
      promotedBy: currentUserId,
    );

    await _saveCommunity();
    return true;
  }

  Future<bool> promoteVoiceRoom({required String roomId, int cost = 50}) async {
    if (roomId.trim().isEmpty || cost <= 0) return false;

    if (isVoiceRoomSpotlighted(roomId)) {
      return false;
    }

    if (!CoinService.spend(cost)) {
      return false;
    }

    _spotlightVoiceRooms[roomId] = currentUserId;
    await _saveSpotlightVoiceRooms();
    return true;
  }

  String timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);

    if (diff.inMinutes < 1) {
      return 'Just now';
    }

    if (diff.inHours < 1) {
      return '${diff.inMinutes} min ago';
    }

    if (diff.inDays < 1) {
      return '${diff.inHours} hr ago';
    }

    return '${diff.inDays} days ago';
  }

  String getUserName(String userId) {
    String usable(String? value) {
      final name = value?.trim() ?? '';
      if (name.isEmpty) return '';
      final normalized = name.toLowerCase();
      if (normalized == 'user' || normalized == 'dudivo user') return '';
      return name;
    }

    if (_profile != null && _profile!.id == userId) {
      final name = usable(_profile!.displayName);
      if (name.isNotEmpty) return name;
    }

    if (_account != null && _account!.id == userId) {
      final name = usable(_account!.name);
      if (name.isNotEmpty) return name;
    }

    final firebaseName = usable(FirebaseAuth.instance.currentUser?.displayName);
    if (firebaseName.isNotEmpty &&
        userId == FirebaseAuth.instance.currentUser?.uid) {
      return firebaseName;
    }

    final person = _people.where((p) => p.id == userId);
    if (person.isNotEmpty) {
      final name = usable(person.first.name);
      if (name.isNotEmpty) return name;
    }

    return 'DUDIVO Member';
  }

  UserProfile? getProfileWithEchoCount(String userId) {
    if (_profile != null && _profile!.id == userId) {
      return _profile!.copyWith(echoCount: echoCount(userId));
    }

    return null;
  }

  bool hasEchoed(String userId) {
    return _echoes.any(
      (e) => e.fromUserId == currentUserId && e.toUserId == userId,
    );
  }

  Future<void> echoUser(String userId) async {
    if (userId == currentUserId) return;

    if (hasEchoed(userId)) return;

    final echo = Echo(
      id: 'echo-${DateTime.now().millisecondsSinceEpoch}',

      fromUserId: currentUserId,

      toUserId: userId,

      createdAt: DateTime.now(),
    );

    _echoes.add(echo);

    await _box.put(
      'echoes',

      _echoes
          .map(
            (e) => {
              'id': e.id,

              'fromUserId': e.fromUserId,

              'toUserId': e.toUserId,

              'createdAt': e.createdAt.toIso8601String(),
            },
          )
          .toList(),
    );
  }

  Future<void> toggleEcho(String userId) async {
    if (hasEchoed(userId)) {
      await removeEcho(userId);
    } else {
      await echoUser(userId);
    }
  }

  Future<void> removeEcho(String userId) async {
    _echoes.removeWhere(
      (e) => e.fromUserId == currentUserId && e.toUserId == userId,
    );

    await _box.put(
      'echoes',

      _echoes
          .map(
            (e) => {
              'id': e.id,

              'fromUserId': e.fromUserId,

              'toUserId': e.toUserId,

              'createdAt': e.createdAt.toIso8601String(),
            },
          )
          .toList(),
    );
  }

  int echoCount(String userId) {
    return _echoes.where((e) => e.toUserId == userId).length;
  }

  bool get isMatching => _isMatching;

  Future<MatchResult?> startMatching(MatchRequest request) async {
    _isMatching = true;

    List<Person> available = _people
        .where((p) => p.id != request.userId)
        .toList();

    if (request.type == MatchType.interest) {
      available = available
          .where(
            (person) => person.interests.any(
              (interest) => request.interests.contains(interest),
            ),
          )
          .toList();
    }

    if (available.isEmpty) {
      return null;
    }

    final person = available[DateTime.now().millisecond % available.length];

    return MatchResult(
      userId: person.id,

      name: person.name,

      username: person.username,

      interests: person.interests,
    );
  }

  void stopMatching() {
    _isMatching = false;
  }

  List<Report> get reports => List.unmodifiable(_reports);

  List<Violation> get violations => List.unmodifiable(_violations);

  Future<void> submitReport({
    required String reportedUserId,

    required ReportReason reason,

    required String details,
  }) async {
    final report = Report(
      id: 'report-${DateTime.now().millisecondsSinceEpoch}',

      reporterId: currentUserId,

      reportedUserId: reportedUserId,

      reason: reason,

      details: details,

      createdAt: DateTime.now(),
    );

    _reports.add(report);

    await _box.put(
      'reports',

      _reports
          .map(
            (r) => {
              'id': r.id,

              'reporterId': r.reporterId,

              'reportedUserId': r.reportedUserId,

              'reason': r.reason.name,

              'details': r.details,

              'createdAt': r.createdAt.toIso8601String(),
            },
          )
          .toList(),
    );
  }

  UserRole get userRole => _userRole;

  bool get isBanned => _isBanned;

  Future<void> addViolation({
    required String userId,

    required String reason,
  }) async {
    final violation = Violation(
      id: 'violation-${DateTime.now().millisecondsSinceEpoch}',

      userId: userId,

      reason: reason,

      createdAt: DateTime.now(),

      active: true,
    );

    _violations.add(violation);

    await _box.put(
      'violations',

      _violations
          .map(
            (v) => {
              'id': v.id,

              'userId': v.userId,

              'reason': v.reason,

              'createdAt': v.createdAt.toIso8601String(),

              'active': v.active,
            },
          )
          .toList(),
    );
  }

  void setRole(UserRole role) {
    _userRole = role;
  }

  void banUser() {
    _isBanned = true;
  }

  void unbanUser() {
    _isBanned = false;
  }

  List<Appeal> get appeals => List.unmodifiable(_appeals);

  Future<void> submitAppeal(String message) async {
    final appeal = Appeal(
      id: 'appeal-${DateTime.now().millisecondsSinceEpoch}',

      userId: currentUserId,

      message: message,

      createdAt: DateTime.now(),
    );

    _appeals.add(appeal);

    await _box.put(
      'appeals',

      _appeals
          .map(
            (a) => {
              'id': a.id,

              'userId': a.userId,

              'message': a.message,

              'createdAt': a.createdAt.toIso8601String(),
            },
          )
          .toList(),
    );
  }

  List<SystemConversation> get systemConversations =>
      List.unmodifiable(_systemConversations);

  List<DudieTopic> get dudieTopics => List.unmodifiable(_dudieTopics);

  SystemProfile get dudie => Dudie.profile;

  Future<void> createDudiePost({
    required String title,

    required String content,

    required DudiePostType type,
  }) async {
    final post = DudieTopic(
      id: 'dudie-${DateTime.now().millisecondsSinceEpoch}',

      title: title,

      content: content,

      type: type,

      createdAt: DateTime.now(),

      active: true,
    );

    _dudieTopics.add(post);

    await _box.put(
      'dudie_topics',

      _dudieTopics
          .map(
            (p) => {
              'id': p.id,

              'title': p.title,

              'content': p.content,

              'type': p.type.name,

              'createdAt': p.createdAt.toIso8601String(),

              'active': p.active,
            },
          )
          .toList(),
    );
  }

  Future<void> createDefaultDudiePosts() async {
    if (_dudieTopics.isNotEmpty) return;

    await createDudiePost(
      title: 'Welcome to DUDIVO 🐥',

      content:
          'Start conversations, respect voices, and build a friendly community.',

      type: DudiePostType.guideline,
    );

    await createDudiePost(
      title: 'Daily Question',

      content: 'What is something new you learned today?',

      type: DudiePostType.topic,
    );
  }

  Future<void> createDudieConversation() async {
    final conversations = getConversations();

    final hasDudieConversation = conversations.any(
      (conversation) => conversation.id == 'conversation-dudie',
    );

    if (!hasDudieConversation) {
      conversations.add(
        Conversation(
          id: 'conversation-dudie',
          personId: 'dudie',
          personName: 'DUDIE 🐥',
          lastMessage: '',
          updatedAt: DateTime.now(),
          unreadCount: 0,
        ),
      );

      await _saveConversations(conversations);
    }

    final existing = _box.get('dudie_conversation_initialized');

    if (existing == true) {
      return;
    }

    final now = DateTime.now();

    final welcome = DudieMessage(
      id: 'dudie-welcome',
      conversationId: 'conversation-dudie',
      text:
          'Welcome to DUDIVO! 🐥\n\n'
          'I’m DUDIE, the official DUDIVO account. '
          'I’m here to help you discover conversations, '
          'understand DUDIVO, and find your way around the app.\n\n'
          'You can message me anytime with questions or feedback. '
          'Have fun, stay respectful, and enjoy meeting new people! 💛',
      createdAt: now,
    );

    _dudieMessages.clear();
    _dudieMessages.add(welcome);

    await _box.put(
      'dudie_messages',
      _dudieMessages
          .map(
            (message) => {
              'id': message.id,
              'conversationId': message.conversationId,
              'text': message.text,
              'createdAt': message.createdAt.toIso8601String(),
            },
          )
          .toList(),
    );

    await _box.put('dudie_conversation_initialized', true);
  }

  Future<void> sendDudieMessage(String text) async {
    final message = DudieMessage(
      id: 'dudie-message-${DateTime.now().millisecondsSinceEpoch}',

      conversationId: 'conversation-dudie',

      text: text,

      createdAt: DateTime.now(),
    );

    _dudieMessages.add(message);

    await _box.put(
      'dudie_messages',

      _dudieMessages
          .map(
            (m) => {
              'id': m.id,

              'conversationId': m.conversationId,

              'text': m.text,

              'createdAt': m.createdAt.toIso8601String(),
            },
          )
          .toList(),
    );
  }

  Future<void> awardBadge({
    required String badgeName,

    required String reason,

    required String meaning,
  }) async {
    final message =
        """

🐥 DUDIE


Congratulations! 🎉


You received the $badgeName badge.


Why you got it:

$reason


What this badge means:

$meaning


Keep being a valuable part of DUDIVO!

""";

    await sendDudieMessage(message);
  }

  Future<void> giveBadge({
    required String userId,

    required String badgeName,

    required String reason,
  }) async {
    final badge = UserBadge(
      id: 'badge-${DateTime.now().millisecondsSinceEpoch}',

      userId: userId,

      badgeName: badgeName,

      reason: reason,

      receivedAt: DateTime.now(),
    );

    _userBadges.add(badge);

    await sendDudieMessage("""

🐥 DUDIE


Congratulations! 🎉


You received:

$badgeName


Why you received it:

$reason


Keep making DUDIVO a better place!

""");
  }

  String? getProfileImage(String userId) {
    if (_profile != null && _profile!.id == userId) {
      return null;
    }

    return null;
  }

  Future<void> _loadProfileSettings() async {
    final data = _box.get('profileSettings');

    if (data == null) {
      return;
    }

    _profileSettings = ProfileSettings(
      discoverable: data['discoverable'] ?? false,

      allowEcho: data['allowEcho'] ?? true,

      showOnlineStatus: data['showOnlineStatus'] ?? true,

      showBadges: data['showBadges'] ?? true,
    );
  }

  Future<void> saveProfileSettings() async {
    await _box.put('profileSettings', {
      'discoverable': _profileSettings.discoverable,

      'allowEcho': _profileSettings.allowEcho,

      'showOnlineStatus': _profileSettings.showOnlineStatus,

      'showBadges': _profileSettings.showBadges,
    });
  }

  UserProfile? getUserProfile(String userId) {
    if (_profile != null && _profile!.id == userId) {
      return _profile;
    }

    return null;
  }

  bool isProfileOwner(String userId) {
    return currentUserId == userId;
  }

  bool canTalkTo(String userId) {
    if (userId == currentUserId) return false;
    return true;
  }

  void clearProfileCache() {
    _profile = null;
  }

  bool get hasProfile {
    return _profile != null;
  }

  String get profileDisplayName {
    return _profile?.name ?? 'User';
  }

  Future<void> updateProfileImagePath(String? path) async {
    if (_account == null) {
      return;
    }

    _account = _account!.copyWith(profileImagePath: path);

    await _box.put('account', {
      'id': _account!.id,
      'phoneNumber': _account!.phoneNumber,
      'name': _account!.name,
      'username': _account!.username,
      'profileCode': _account!.profileCode,
      'bio': _account!.bio,
      'profileImagePath': _account!.profileImagePath,
    });

    if (_profile != null) {
      _profile = _profile!.copyWith(profileImagePath: path);
    }
  }

  Future<void> updateAccountName(String name) async {
    if (_account == null) {
      return;
    }

    _account = Account(
      id: _account!.id,
      phoneNumber: _account!.phoneNumber,
      name: name,
      username: _account!.username,
      profileCode: _account!.profileCode,
      bio: _account!.bio,
      profileImagePath: _account!.profileImagePath,
      isLoggedIn: true,
    );

    await _box.put('account', {
      'id': _account!.id,
      'phoneNumber': _account!.phoneNumber,
      'name': _account!.name,
      'username': _account!.username,
      'profileCode': _account!.profileCode,
      'bio': _account!.bio,
      'profileImagePath': _account!.profileImagePath,
    });
  }

  Future<void> updateAccountBio(String bio) async {
    if (_account == null) {
      return;
    }

    _account = Account(
      id: _account!.id,
      phoneNumber: _account!.phoneNumber,
      name: _account!.name,
      username: _account!.username,
      profileCode: _account!.profileCode,
      bio: bio,
      profileImagePath: _account!.profileImagePath,
      isLoggedIn: true,
    );

    await _box.put('account', {
      'id': _account!.id,
      'phoneNumber': _account!.phoneNumber,
      'name': _account!.name,
      'username': _account!.username,
      'profileCode': _account!.profileCode,
      'bio': _account!.bio,
      'profileImagePath': _account!.profileImagePath,
    });
  }

  Future<void> updateAccountUsername(String username) async {
    if (_account == null) {
      return;
    }

    _account = Account(
      id: _account!.id,
      phoneNumber: _account!.phoneNumber,
      name: _account!.name,
      username: username,
      profileCode: _account!.profileCode,
      bio: _account!.bio,
      profileImagePath: _account!.profileImagePath,
      isLoggedIn: true,
    );

    await _box.put('account', {
      'id': _account!.id,
      'phoneNumber': _account!.phoneNumber,
      'name': _account!.name,
      'username': _account!.username,
      'profileCode': _account!.profileCode,
      'bio': _account!.bio,
      'profileImagePath': _account!.profileImagePath,
    });
  }

  String get accountDisplayName {
    return _account?.name ?? 'User';
  }

  String get accountUsername {
    return _account?.username ?? '';
  }

  Future<void> logout() async {
    await logOut();
  }

  Future<void> refreshProfile() async {
    final data = _box.get('profile');

    if (data == null) {
      return;
    }

    _profile = UserProfile(
      id: data['id'],
      name: data['name'],
      username: data['username'] ?? '',
      profileCode: data['profileCode'] ?? '',
      bio: data['bio'] ?? '',
      echoCount: data['echoCount'] ?? 0,
      interests: data['interests'] ?? [],
      isOnline: data['isOnline'] ?? false,
      lastActive: DateTime.now(),
    );
  }

  String get profileName {
    return _profile?.name ?? 'User';
  }

  String get profileBio {
    return _profile?.bio ?? '';
  }

  bool hasProfileFor(String userId) {
    return _profile != null && _profile!.id == userId;
  }

  Future<void> deleteProfileData() async {
    _profile = null;

    await _box.delete('profile');
  }

  Map<String, dynamic> getProfileSummary() {
    return {
      'id': _profile?.id,

      'name': _profile?.name ?? 'User',

      'bio': _profile?.bio ?? '',

      'loggedIn': isLoggedIn,
    };
  }

  Future<void> saveProfileSummary() async {
    await _box.put('profileSummary', getProfileSummary());
  }

  bool canEditProfile(String userId) {
    return currentUserId == userId;
  }

  String profileLabel(String userId) {
    if (hasProfileFor(userId)) {
      return profileName;
    }

    return 'User';
  }

  Future<void> addFollower(String userId) async {
    final followers = List<String>.from(
      _box.get('followers', defaultValue: []),
    );

    if (!followers.contains(userId)) {
      followers.add(userId);
    }

    await _box.put('followers', followers);
  }

  Future<void> removeFollower(String userId) async {
    final followers = List<String>.from(
      _box.get('followers', defaultValue: []),
    );

    followers.remove(userId);

    await _box.put('followers', followers);
  }

  List<String> get followers {
    return List<String>.from(_box.get('followers', defaultValue: []));
  }

  bool isFollowing(String userId) {
    return followers.contains(userId);
  }

  int get followerCount {
    return followers.length;
  }

  Future<void> toggleFollow(String userId) async {
    if (isFollowing(userId)) {
      await removeFollower(userId);
    } else {
      await addFollower(userId);
    }
  }

  Future<void> addFollowing(String userId) async {
    final following = List<String>.from(
      _box.get('following', defaultValue: []),
    );

    if (!following.contains(userId)) {
      following.add(userId);
    }

    await _box.put('following', following);
  }

  Future<void> removeFollowing(String userId) async {
    final following = List<String>.from(
      _box.get('following', defaultValue: []),
    );

    following.remove(userId);

    await _box.put('following', following);
  }

  List<String> get following {
    return List<String>.from(_box.get('following', defaultValue: []));
  }

  bool isFollowingUser(String userId) {
    return following.contains(userId);
  }

  int get followingCount {
    return following.length;
  }

  Future<void> toggleFollowing(String userId) async {
    if (isFollowingUser(userId)) {
      await removeFollowing(userId);
    } else {
      await addFollowing(userId);
    }
  }

  Map<String, int> getSocialStats(String userId) {
    return {'followers': followerCount, 'following': followingCount};
  }

  bool canInteractWithUser(String userId) {
    return userId != currentUserId;
  }

  Future<void> clearSocialData() async {
    await _box.delete('followers');

    await _box.delete('following');
  }

  Future<void> addFriend(String userId) async {
    final friends = List<String>.from(_box.get('friends', defaultValue: []));

    if (!friends.contains(userId)) {
      friends.add(userId);
    }

    await _box.put('friends', friends);
  }

  Future<void> removeFriend(String userId) async {
    final friends = List<String>.from(_box.get('friends', defaultValue: []));

    friends.remove(userId);

    await _box.put('friends', friends);
  }

  List<String> get friends {
    return List<String>.from(_box.get('friends', defaultValue: []));
  }

  bool isFriend(String userId) {
    return friends.contains(userId);
  }

  int get friendCount {
    return friends.length;
  }

  Future<void> sendFriendRequest(String userId) async {
    final requests = List<String>.from(
      _box.get('friendRequests', defaultValue: []),
    );

    if (!requests.contains(userId)) {
      requests.add(userId);
    }

    await _box.put('friendRequests', requests);
  }

  Future<void> acceptFriendRequest(String userId) async {
    await addFriend(userId);

    final requests = List<String>.from(
      _box.get('friendRequests', defaultValue: []),
    );

    requests.remove(userId);

    await _box.put('friendRequests', requests);
  }

  Future<void> rejectFriendRequest(String userId) async {
    final requests = List<String>.from(
      _box.get('friendRequests', defaultValue: []),
    );

    requests.remove(userId);

    await _box.put('friendRequests', requests);
  }

  List<String> get friendRequests {
    return List<String>.from(_box.get('friendRequests', defaultValue: []));
  }

  bool hasPendingFriendRequest(String userId) {
    return friendRequests.contains(userId);
  }

  Future<void> clearFriendData() async {
    await _box.delete('friends');

    await _box.delete('friendRequests');
  }

  Map<String, int> getFriendStats() {
    return {'friends': friendCount, 'requests': friendRequests.length};
  }

  Future<void> addBlockedUser(String userId) async {
    final blocked = List<String>.from(
      _box.get('blockedUsers', defaultValue: []),
    );

    if (!blocked.contains(userId)) {
      blocked.add(userId);
    }

    await _box.put('blockedUsers', blocked);
  }

  Future<void> removeBlockedUser(String userId) async {
    final blocked = List<String>.from(
      _box.get('blockedUsers', defaultValue: []),
    );

    blocked.remove(userId);

    await _box.put('blockedUsers', blocked);
  }

  List<String> get blockedUsers {
    return List<String>.from(_box.get('blockedUsers', defaultValue: []));
  }

  bool isBlocked(String userId) {
    return blockedUsers.contains(userId);
  }

  int get blockedCount {
    return blockedUsers.length;
  }

  void blockUser(String userId) {
    final id = userId.trim();

    if (id.isEmpty || id == currentUserId) {
      return;
    }

    final blocked = List<String>.from(
      _box.get('blockedUsers', defaultValue: const <dynamic>[]),
    );

    if (!blocked.contains(id)) {
      blocked.add(id);
    }

    _box.put('blockedUsers', blocked);
  }

  Future<void> reportUser(String userId, String reason) async {
    final reports = List<Map<String, dynamic>>.from(
      _box.get('reports', defaultValue: []),
    );

    reports.add({
      'userId': userId,
      'reason': reason,
      'createdAt': DateTime.now().toIso8601String(),
    });

    await _box.put('reports', reports);
  }

  List<Map<String, dynamic>> get safetyReports {
    return List<Map<String, dynamic>>.from(
      _box.get('reports', defaultValue: []),
    );
  }

  Future<void> clearReports() async {
    await _box.delete('reports');
  }

  bool canReportUser(String userId) {
    return userId != currentUserId;
  }

  bool hasReportedUser(String userId) {
    return safetyReports.any((report) => report['userId'] == userId);
  }

  Map<String, int> getSafetyStats() {
    return {'blocked': blockedCount, 'reports': safetyReports.length};
  }

  Future<void> clearSafetyData() async {
    await _box.delete('blockedUsers');

    await _box.delete('reports');
  }

  Future<void> addMutedUser(String userId) async {
    final muted = List<String>.from(_box.get('mutedUsers', defaultValue: []));

    if (!muted.contains(userId)) {
      muted.add(userId);
    }

    await _box.put('mutedUsers', muted);
  }

  Future<void> removeMutedUser(String userId) async {
    final muted = List<String>.from(_box.get('mutedUsers', defaultValue: []));

    muted.remove(userId);

    await _box.put('mutedUsers', muted);
  }

  List<String> get mutedUsers {
    return List<String>.from(_box.get('mutedUsers', defaultValue: []));
  }

  bool isMuted(String userId) {
    return mutedUsers.contains(userId);
  }

  int get mutedCount {
    return mutedUsers.length;
  }

  Future<void> addFavoriteTopic(String topicId) async {
    final favorites = List<String>.from(
      _box.get('favoriteTopics', defaultValue: []),
    );

    if (!favorites.contains(topicId)) {
      favorites.add(topicId);
    }

    await _box.put('favoriteTopics', favorites);
  }

  Future<void> removeFavoriteTopic(String topicId) async {
    final favorites = List<String>.from(
      _box.get('favoriteTopics', defaultValue: []),
    );

    favorites.remove(topicId);

    await _box.put('favoriteTopics', favorites);
  }

  List<String> get favoriteTopics {
    return List<String>.from(_box.get('favoriteTopics', defaultValue: []));
  }

  bool isFavoriteTopic(String topicId) {
    return favoriteTopics.contains(topicId);
  }

  Future<void> toggleFavoriteTopic(String topicId) async {
    if (isFavoriteTopic(topicId)) {
      await removeFavoriteTopic(topicId);
    } else {
      await addFavoriteTopic(topicId);
    }
  }

  Future<void> clearMuteData() async {
    await _box.delete('mutedUsers');
  }

  Future<void> clearFavoriteData() async {
    await _box.delete('favoriteTopics');
  }

  Map<String, int> get preferenceStats {
    return {'muted': mutedCount, 'favorites': favoriteTopics.length};
  }

  Future<void> addRecentTopic(String topicId) async {
    final recent = List<String>.from(
      _box.get('recentTopics', defaultValue: []),
    );

    recent.remove(topicId);
    recent.insert(0, topicId);

    if (recent.length > 20) {
      recent.removeRange(20, recent.length);
    }

    await _box.put('recentTopics', recent);
  }

  List<String> get recentTopics {
    return List<String>.from(_box.get('recentTopics', defaultValue: []));
  }

  Future<void> clearRecentTopics() async {
    await _box.delete('recentTopics');
  }

  bool isRecentTopic(String topicId) {
    return recentTopics.contains(topicId);
  }

  Future<void> addRecentUser(String userId) async {
    final recent = List<String>.from(_box.get('recentUsers', defaultValue: []));

    recent.remove(userId);
    recent.insert(0, userId);

    if (recent.length > 20) {
      recent.removeRange(20, recent.length);
    }

    await _box.put('recentUsers', recent);
  }

  List<String> get recentUsers {
    return List<String>.from(_box.get('recentUsers', defaultValue: []));
  }

  Future<void> clearRecentUsers() async {
    await _box.delete('recentUsers');
  }

  bool isRecentUser(String userId) {
    return recentUsers.contains(userId);
  }

  Future<void> addRecentSearch(String query) async {
    final searches = List<String>.from(
      _box.get('recentSearches', defaultValue: []),
    );

    final value = query.trim();

    if (value.isEmpty) {
      return;
    }

    searches.remove(value);
    searches.insert(0, value);

    if (searches.length > 20) {
      searches.removeRange(20, searches.length);
    }

    await _box.put('recentSearches', searches);
  }

  List<String> get recentSearches {
    return List<String>.from(_box.get('recentSearches', defaultValue: []));
  }

  Future<void> removeRecentSearch(String query) async {
    final searches = List<String>.from(
      _box.get('recentSearches', defaultValue: []),
    );

    searches.remove(query);

    await _box.put('recentSearches', searches);
  }

  Future<void> clearRecentSearches() async {
    await _box.delete('recentSearches');
  }

  Map<String, int> get activityStats {
    return {
      'recentTopics': recentTopics.length,
      'recentUsers': recentUsers.length,
      'recentSearches': recentSearches.length,
    };
  }

  Future<void> clearActivityHistory() async {
    await clearRecentTopics();
    await clearRecentUsers();
    await clearRecentSearches();
  }

  Future<void> removeRecentTopic(String topicId) async {
    final recent = List<String>.from(
      _box.get('recentTopics', defaultValue: []),
    );

    recent.remove(topicId);

    await _box.put('recentTopics', recent);
  }

  Future<void> removeRecentUser(String userId) async {
    final recent = List<String>.from(_box.get('recentUsers', defaultValue: []));

    recent.remove(userId);

    await _box.put('recentUsers', recent);
  }

  Future<void> saveActivitySnapshot() async {
    await _box.put('activitySnapshot', activityStats);
  }

  Map<String, dynamic> get activitySnapshot {
    final value = _box.get('activitySnapshot', defaultValue: {});

    return Map<String, dynamic>.from(value);
  }

  bool get hasRecentActivity {
    return recentTopics.isNotEmpty ||
        recentUsers.isNotEmpty ||
        recentSearches.isNotEmpty;
  }

  Future<void> clearAllLocalActivity() async {
    await clearActivityHistory();

    await _box.delete('activitySnapshot');
  }
}
