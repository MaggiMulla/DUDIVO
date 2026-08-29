enum CallRequestStatus {
  pending,
  accepted,
  declined,
}

class CallRequest {
  final String id;
  final String fromUserId;
  final String fromName;
  final String fromUsername;
  final String toUserId;
  final String toName;
  final String toUsername;
  final DateTime createdAt;
  final CallRequestStatus status;

  const CallRequest({
    required this.id,
    required this.fromUserId,
    required this.fromName,
    required this.fromUsername,
    required this.toUserId,
    required this.toName,
    required this.toUsername,
    required this.createdAt,
    required this.status,
  });

  CallRequest copyWith({
    CallRequestStatus? status,
  }) {
    return CallRequest(
      id: id,
      fromUserId: fromUserId,
      fromName: fromName,
      fromUsername: fromUsername,
      toUserId: toUserId,
      toName: toName,
      toUsername: toUsername,
      createdAt: createdAt,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'fromUserId': fromUserId,
      'fromName': fromName,
      'fromUsername': fromUsername,
      'toUserId': toUserId,
      'toName': toName,
      'toUsername': toUsername,
      'createdAt': createdAt.toIso8601String(),
      'status': status.name,
    };
  }

  factory CallRequest.fromMap(Map<dynamic, dynamic> data) {
    final statusName =
        data['status']?.toString() ?? 'pending';

    final status = CallRequestStatus.values.firstWhere(
      (value) => value.name == statusName,
      orElse: () => CallRequestStatus.pending,
    );

    return CallRequest(
      id: data['id']?.toString() ?? '',
      fromUserId:
          data['fromUserId']?.toString() ?? '',
      fromName:
          data['fromName']?.toString() ?? '',
      fromUsername:
          data['fromUsername']?.toString() ?? '',
      toUserId:
          data['toUserId']?.toString() ?? '',
      toName:
          data['toName']?.toString() ?? '',
      toUsername:
          data['toUsername']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(
                data['createdAt']?.toString() ?? '',
              ) ??
              DateTime.now(),
      status: status,
    );
  }
}
