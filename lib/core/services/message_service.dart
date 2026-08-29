import '../models/message.dart';


class MessageService {

  static List<Message> sort(
      List<Message> messages,
  ){

    final list =
        List<Message>.from(
          messages,
        );


    list.sort(
      (a,b)=>
          a.createdAt.compareTo(
            b.createdAt,
          ),
    );


    return list;

  }

}
