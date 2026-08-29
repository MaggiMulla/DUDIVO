import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/person.dart';


class SearchPage extends StatefulWidget {

  const SearchPage({
    super.key,
  });


  @override
  State<SearchPage> createState() =>
      _SearchPageState();

}



class _SearchPageState
    extends State<SearchPage>{

  final repository =
      AppRepository.instance;

  String query = '';


  List<Person> get users {

    return repository.searchPeople(
      query,
    );

  }


  @override
  Widget build(BuildContext context){

    final results =
        users;


    return Scaffold(

      appBar:
          AppBar(

            title:
                const Text(
                  'Search',
                ),

          ),


      body:
          Column(

            children:[


              Padding(

                padding:
                    const EdgeInsets.all(16),

                child:
                    TextField(

                      decoration:
                          const InputDecoration(

                            hintText:
                                'Search name, username or profile code',

                            prefixIcon:
                                Icon(
                                  Icons.search,
                                ),

                            border:
                                OutlineInputBorder(),

                          ),

                      onChanged:
                          (value){

                            setState((){

                              query =
                                  value;

                            });

                          },

                    ),

              ),


              if(!repository.profileSettings.discoverable)

                const Padding(

                  padding:
                      EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),

                  child:
                      Row(

                        children:[

                          Icon(
                            Icons.visibility_off,
                          ),

                          SizedBox(
                            width: 8,
                          ),

                          Expanded(

                            child:
                                Text(
                                  'Your profile is hidden from search.',
                                ),

                          ),

                        ],

                      ),

                ),


              Expanded(

                child:
                    results.isEmpty

                        ? Center(

                            child:
                                Text(
                                  query.trim().isEmpty
                                      ? 'No users to show'
                                      : 'No users found',
                                ),

                          )

                        : ListView.builder(

                            itemCount:
                                results.length,

                            itemBuilder:
                                (context,index){

                                  final user =
                                      results[index];


                                  return ListTile(

                                    leading:
                                        CircleAvatar(

                                          child:
                                              Text(
                                                user.name
                                                    .trim()
                                                    .isEmpty
                                                    ? '?'
                                                    : user.name
                                                        .trim()[0]
                                                        .toUpperCase(),
                                              ),

                                        ),


                                    title:
                                        Text(
                                          user.name,
                                        ),


                                    subtitle:
                                        Text(
                                          user.username,
                                        ),


                                    trailing:
                                        Text(
                                          user.profileCode,
                                          style:
                                              Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                        ),

                                  );

                                },

                          ),

              ),

            ],

          ),

    );

  }

}
