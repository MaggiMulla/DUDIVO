class Violation {

  final String id;

  final String userId;

  final String reason;

  final DateTime createdAt;

  final bool active;


  const Violation({

    required this.id,

    required this.userId,

    required this.reason,

    required this.createdAt,

    required this.active,

  });

}
