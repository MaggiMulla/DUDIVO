class Account {
  final String id;
  final String phoneNumber;
  final String name;
  final String username;
  final String profileCode;
  final String bio;
  final String? profileImagePath;
  final bool isLoggedIn;

  const Account({
    required this.id,
    required this.phoneNumber,
    required this.name,
    required this.username,
    required this.profileCode,
    required this.bio,
    this.profileImagePath,
    required this.isLoggedIn,
  });

  Account copyWith({
    String? id,
    String? phoneNumber,
    String? name,
    String? username,
    String? profileCode,
    String? bio,
    String? profileImagePath,
    bool? isLoggedIn,
  }) {
    return Account(
      id: id ?? this.id,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      name: name ?? this.name,
      username: username ?? this.username,
      profileCode: profileCode ?? this.profileCode,
      bio: bio ?? this.bio,
      profileImagePath:
          profileImagePath ?? this.profileImagePath,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
    );
  }
}
