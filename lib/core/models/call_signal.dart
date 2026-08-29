enum CallSignalType {
  offer,
  answer,
  iceCandidate,
  end,
}

class CallSignal {
  final String callId;
  final String fromUserId;
  final String toUserId;
  final CallSignalType type;
  final String? sdp;
  final String? sdpMid;
  final int? sdpMLineIndex;
  final String? candidate;
  final DateTime createdAt;

  const CallSignal({
    required this.callId,
    required this.fromUserId,
    required this.toUserId,
    required this.type,
    this.sdp,
    this.sdpMid,
    this.sdpMLineIndex,
    this.candidate,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'callId': callId,
      'fromUserId': fromUserId,
      'toUserId': toUserId,
      'type': type.name,
      'sdp': sdp,
      'sdpMid': sdpMid,
      'sdpMLineIndex': sdpMLineIndex,
      'candidate': candidate,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CallSignal.fromMap(
    Map<dynamic, dynamic> data,
  ) {
    final typeName =
        data['type']?.toString() ?? 'end';

    final type = CallSignalType.values.firstWhere(
      (value) => value.name == typeName,
      orElse: () => CallSignalType.end,
    );

    return CallSignal(
      callId: data['callId']?.toString() ?? '',
      fromUserId:
          data['fromUserId']?.toString() ?? '',
      toUserId:
          data['toUserId']?.toString() ?? '',
      type: type,
      sdp: data['sdp']?.toString(),
      sdpMid: data['sdpMid']?.toString(),
      sdpMLineIndex:
          data['sdpMLineIndex'] is int
              ? data['sdpMLineIndex'] as int
              : int.tryParse(
                  data['sdpMLineIndex']?.toString() ?? '',
                ),
      candidate:
          data['candidate']?.toString(),
      createdAt:
          DateTime.tryParse(
            data['createdAt']?.toString() ?? '',
          ) ??
          DateTime.now(),
    );
  }
}
