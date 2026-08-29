enum ReportReason {

  harassment,

  spam,

  inappropriateContent,

  fakeAccount,

  other,

}



class Report {

  final String id;

  final String reporterId;

  final String reportedUserId;

  final ReportReason reason;

  final String details;

  final DateTime createdAt;


  const Report({

    required this.id,

    required this.reporterId,

    required this.reportedUserId,

    required this.reason,

    required this.details,

    required this.createdAt,

  });

}
