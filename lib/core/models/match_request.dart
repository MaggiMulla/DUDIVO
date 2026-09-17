enum MatchType {

  random,

  interest,

}



class MatchRequest {

  final String userId;

  final MatchType type;

  final List<String> interests;


  const MatchRequest({

    required this.userId,

    required this.type,

    required this.interests,

  });

}
