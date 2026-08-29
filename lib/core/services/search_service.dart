import '../models/person.dart';


class SearchService {

  static List<Person> search(
    List<Person> users,
    String query,
  ){

    final q =
        query.trim().toLowerCase();


    if(q.isEmpty){
      return users;
    }


    return users.where((user){

      final name =
          user.name.toLowerCase();

      final username =
          user.username.toLowerCase();

      final profileCode =
          user.profileCode.toLowerCase();


      return
          name.contains(q) ||
          username.contains(q) ||
          profileCode.contains(q);

    }).toList();

  }

}
