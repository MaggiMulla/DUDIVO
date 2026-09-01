class UserProfile {
  final String id;

  // Current API.
  final String displayName;

  // Current profile fields.
  final String? username;
  final String? bio;
  final int? age;
  final String? gender;
  final String? location;
  final String? avatarUrl;
  final List<String> languages;
  final List<String> interests;
  final bool online;
  final bool availableForCalls;
  final bool premium;
  final bool founder;
  final int rating;
  final List<String> badges;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  // ------------------------------------------------------------------
  // Backward-compatible DUDIVO fields.
  //
  // Earlier batches used these names. Keeping them as compatibility
  // accessors prevents the repository from breaking while the rest of
  // the application migrates to the newer model names.
  // ------------------------------------------------------------------

  final String? _legacyProfileCode;
  final String? _legacyProfileImagePath;
  final int _legacyEchoCount;
  final bool _legacyIsOnline;
  final DateTime _legacyLastActive;

  UserProfile({
    required this.id,
    String? displayName,
    String? name,
    this.username,
    this.bio,
    this.age,
    this.gender,
    this.location,
    this.avatarUrl,
    this.languages = const [],
    this.interests = const [],
    bool? online,
    bool? isOnline,
    this.availableForCalls = true,
    this.premium = false,
    this.founder = false,
    this.rating = 0,
    this.badges = const [],
    this.createdAt,
    this.updatedAt,

    // Legacy constructor parameters.
    String? profileCode,
    String? profileImagePath,
    int? echoCount,
    DateTime? lastActive,
  })  : displayName = _chooseString(
          displayName,
          name,
          fallback: 'DUDIVO User',
        ),
        online = online ?? isOnline ?? false,
        _legacyProfileCode = profileCode,
        _legacyProfileImagePath = profileImagePath,
        _legacyEchoCount = echoCount ?? 0,
        _legacyIsOnline = isOnline ?? online ?? false,
        _legacyLastActive =
            lastActive ??
            updatedAt ??
            createdAt ??
            DateTime.fromMillisecondsSinceEpoch(0);

  static String _chooseString(
    String? primary,
    String? secondary, {
    required String fallback,
  }) {
    final first = primary?.trim();
    if (first != null && first.isNotEmpty) {
      return first;
    }

    final second = secondary?.trim();
    if (second != null && second.isNotEmpty) {
      return second;
    }

    return fallback;
  }

  // ------------------------------------------------------------------
  // Legacy getters.
  // ------------------------------------------------------------------

  String get name => displayName;

  String get profileCode => _legacyProfileCode ?? '';

  String? get profileImagePath => _legacyProfileImagePath ?? avatarUrl;

  int get echoCount => _legacyEchoCount;

  bool get isOnline => _legacyIsOnline || online;

  DateTime get lastActive => _legacyLastActive;

  UserProfile copyWith({
    String? displayName,
    String? name,
    String? username,
    String? bio,
    int? age,
    String? gender,
    String? location,
    String? avatarUrl,
    List<String>? languages,
    List<String>? interests,
    bool? online,
    bool? isOnline,
    bool? availableForCalls,
    bool? premium,
    bool? founder,
    int? rating,
    List<String>? badges,
    DateTime? createdAt,
    DateTime? updatedAt,

    // Legacy fields.
    String? profileCode,
    String? profileImagePath,
    bool clearProfileImage = false,
    int? echoCount,
    DateTime? lastActive,
  }) {
    return UserProfile(
      id: id,
      displayName: displayName ?? name ?? this.displayName,
      username: username ?? this.username,
      bio: bio ?? this.bio,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      location: location ?? this.location,
      avatarUrl: clearProfileImage
          ? null
          : avatarUrl ??
              profileImagePath ??
              this.avatarUrl,
      languages: languages ?? this.languages,
      interests: interests ?? this.interests,
      online: online ?? isOnline ?? this.online,
      isOnline: isOnline ?? online ?? this.isOnline,
      availableForCalls:
          availableForCalls ?? this.availableForCalls,
      premium: premium ?? this.premium,
      founder: founder ?? this.founder,
      rating: rating ?? this.rating,
      badges: badges ?? this.badges,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      profileCode:
          profileCode ??
          (this.profileCode.isEmpty ? null : this.profileCode),
      profileImagePath: clearProfileImage
          ? null
          : profileImagePath ??
              this.profileImagePath,
      echoCount: echoCount ?? this.echoCount,
      lastActive: lastActive ?? this.lastActive,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'displayName': displayName,
      'name': name,
      'username': username,
      'bio': bio,
      'age': age,
      'gender': gender,
      'location': location,
      'avatarUrl': avatarUrl,
      'profileCode': profileCode,
      'profileImagePath': profileImagePath,
      'languages': languages,
      'interests': interests,
      'online': online,
      'isOnline': isOnline,
      'availableForCalls': availableForCalls,
      'premium': premium,
      'founder': founder,
      'rating': rating,
      'badges': badges,
      'echoCount': echoCount,
      'lastActive': lastActive.toIso8601String(),
      'createdAt': createdAt?.millisecondsSinceEpoch,
      'updatedAt': updatedAt?.millisecondsSinceEpoch,
    };
  }

  factory UserProfile.fromMap(
    String id,
    Map<dynamic, dynamic> data,
  ) {
    List<String> strings(dynamic value) {
      if (value is Iterable) {
        return value
            .map((item) => item.toString())
            .where((item) => item.trim().isNotEmpty)
            .toList();
      }

      return const [];
    }

    int? integer(dynamic value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      return int.tryParse(value?.toString() ?? '');
    }

    DateTime? date(dynamic value) {
      if (value is DateTime) return value;

      final number = integer(value);
      if (number != null) {
        return DateTime.fromMillisecondsSinceEpoch(number);
      }

      final text = value?.toString().trim() ?? '';
      if (text.isEmpty) return null;

      return DateTime.tryParse(text);
    }

    final displayName =
        (data['displayName'] ??
                data['name'] ??
                'DUDIVO User')
            .toString();

    final legacyLastActive =
        date(data['lastActive']);

    return UserProfile(
      id: id,
      displayName: displayName,
      username: data['username']?.toString(),
      bio: data['bio']?.toString(),
      age: integer(data['age']),
      gender: data['gender']?.toString(),
      location: data['location']?.toString(),
      avatarUrl:
          (data['avatarUrl'] ??
                  data['profileImagePath'])
              ?.toString(),
      languages: strings(data['languages']),
      interests: strings(data['interests']),
      online:
          data['online'] == true ||
          data['isOnline'] == true,
      isOnline:
          data['isOnline'] == true ||
          data['online'] == true,
      availableForCalls:
          data['availableForCalls'] != false,
      premium: data['premium'] == true,
      founder: data['founder'] == true,
      rating: integer(data['rating']) ?? 0,
      badges: strings(data['badges']),
      createdAt: date(data['createdAt']),
      updatedAt: date(data['updatedAt']),
      profileCode:
          data['profileCode']?.toString(),
      profileImagePath:
          data['profileImagePath']?.toString(),
      echoCount:
          integer(data['echoCount']) ?? 0,
      lastActive: legacyLastActive,
    );
  }
}
