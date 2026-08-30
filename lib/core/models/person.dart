class Person {
  final String id;
  final String profileCode;
  final String username;
  final String name;
  final String status;
  final String bio;
  final List<String> interests;

  // Used by the Call Carousel.
  final String language;
  final bool availableForCalls;
  final double rating;

  const Person({
    required this.id,
    required this.profileCode,
    required this.username,
    required this.name,
    required this.status,
    required this.bio,
    required this.interests,
    this.language = 'English',
    this.availableForCalls = true,
    this.rating = 4.8,
  });

  Person copyWith({
    String? profileCode,
    String? username,
    String? name,
    String? status,
    String? bio,
    List<String>? interests,
    String? language,
    bool? availableForCalls,
    double? rating,
  }) {
    return Person(
      id: id,
      profileCode: profileCode ?? this.profileCode,
      username: username ?? this.username,
      name: name ?? this.name,
      status: status ?? this.status,
      bio: bio ?? this.bio,
      interests: interests ?? this.interests,
      language: language ?? this.language,
      availableForCalls:
          availableForCalls ?? this.availableForCalls,
      rating: rating ?? this.rating,
    );
  }
}
