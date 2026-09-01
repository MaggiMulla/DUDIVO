enum EchoRequestStatus { pending, accepted, declined, cancelled }

class EchoRequest {
  final String id;
  final String senderId;
  final String receiverId;
  final EchoRequestStatus status;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const EchoRequest({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.status,
    required this.createdAt,
    this.updatedAt,
  });

  EchoRequest copyWith({EchoRequestStatus? status, DateTime? updatedAt}) {
    return EchoRequest(
      id: id,
      senderId: senderId,
      receiverId: receiverId,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'senderId': senderId,
      'receiverId': receiverId,
      'status': status.name,
      'createdAt': createdAt.toUtc().millisecondsSinceEpoch,
      'updatedAt': updatedAt?.toUtc().millisecondsSinceEpoch,
    };
  }

  factory EchoRequest.fromMap(Map<String, dynamic> map) {
    DateTime parseDate(dynamic value) {
      if (value is int) {
        return DateTime.fromMillisecondsSinceEpoch(
          value,
          isUtc: true,
        ).toLocal();
      }

      if (value is String) {
        return DateTime.tryParse(value) ?? DateTime.now();
      }

      return DateTime.now();
    }

    DateTime? parseNullableDate(dynamic value) {
      if (value == null) {
        return null;
      }

      if (value is int) {
        return DateTime.fromMillisecondsSinceEpoch(
          value,
          isUtc: true,
        ).toLocal();
      }

      if (value is String) {
        return DateTime.tryParse(value);
      }

      return null;
    }

    return EchoRequest(
      id: map['id']?.toString() ?? '',
      senderId: map['senderId']?.toString() ?? '',
      receiverId: map['receiverId']?.toString() ?? '',
      status: EchoRequestStatus.values.firstWhere(
        (value) => value.name == map['status']?.toString(),
        orElse: () => EchoRequestStatus.pending,
      ),
      createdAt: parseDate(map['createdAt']),
      updatedAt: parseNullableDate(map['updatedAt']),
    );
  }
}
