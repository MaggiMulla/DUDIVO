import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import 'community_topic_page.dart';


class CommunityFeedPage extends StatefulWidget {

  const CommunityFeedPage({
    super.key,
  });


  @override
  State<CommunityFeedPage> createState() =>
      _CommunityFeedPageState();

}



class _CommunityFeedPageState extends State<CommunityFeedPage> {


  final repository =
      AppRepository.instance;



  Future<void> createTopic() async {


    final controller =
        TextEditingController();



    await showDialog(

      context: context,

      builder: (_) => AlertDialog(

        title:
            const Text(
              'Create Topic',
            ),


        content:
            TextField(

              controller:
                  controller,

              decoration:
                  const InputDecoration(
                    hintText:
                        'Start a conversation...',
                  ),

            ),


        actions: [

          TextButton(

            onPressed: () =>
                Navigator.pop(context),

            child:
                const Text(
                  'Cancel',
                ),

          ),


          FilledButton(

            onPressed: () async {

              await repository.createCommunityTopic(

                title:
                    'Community Topic',

                content:
                    controller.text.trim(),

              );


              if(!mounted)return;


              Navigator.pop(context);


              setState((){});


            },

            child:
                const Text(
                  'Post',
                ),

          ),

        ],

      ),

    );

  }



  @override
  Widget build(BuildContext context) {


    final topics =
        repository.communityTopics;



    return Scaffold(

      appBar:
          AppBar(

            title:
                const Text(
                  'Community',
                ),

          ),



      floatingActionButton:

          FloatingActionButton(

            onPressed:
                createTopic,

            child:
                const Icon(
                  Icons.add,
                ),

          ),



        body:
            topics.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '🐥 No conversations yet',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Start the first topic!',
                        ),
                      ],
                    ),
                  )
                : ListView.builder(

            padding:
                const EdgeInsets.all(16),


            itemCount:
                topics.length,


            itemBuilder:
                (context,index){


                  final topic =
                      topics[index];



                      final comments =
                          repository.getCommentsForTopic(
                            topic.id,
                          );

                      final likes =
                          repository.getReactionCount(
                            topic.id,
                            '❤️',
                          );

                    return Card(
                        margin: const EdgeInsets.only(
                          bottom: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),

                      child:
                          ListTile(

                            onTap: (){

                              Navigator.push(

                                context,

                                MaterialPageRoute(

                                  builder: (_) =>
                                      CommunityTopicPage(
                                        topic: topic,
                                      ),

                                ),

                              );

                            },


                            title:
                                Text(
                                  topic.title,
                                ),

                            subtitle:
                                Column(

                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,

                                  children: [

                                      Text(
                                        repository.getUserName(
                                          topic.creatorId,
                                        ),
                                      ),

                                      Text(
                                        repository.timeAgo(
                                          topic.createdAt,
                                        ),
                                      ),

                                    Text(
                                      topic.content,
                                    ),

                                    const SizedBox(
                                      height: 8,
                                    ),

                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [

                                          Text(
                                            '💬 ${comments.length} comments',
                                          ),

                                          TextButton(
                                            onPressed: () async {

                                              await repository.toggleCommunityReaction(
                                                topicId: topic.id,
                                                reaction: '❤️',
                                              );

                                              setState((){});

                                            },

                                            child:
                                                Text(
                                                  '❤️ $likes',
                                                ),
                                          ),

                                        ],
                                      ),

                                      TextButton(

                                        onPressed: () async {

                                          await repository.toggleCommunityReaction(

                                            topicId: topic.id,

                                            reaction: '❤️',

                                          );

                                          setState((){});

                                        },

                                        child:
                                            Text(
                                              '❤️ $likes',
                                            ),

                                      ),

                                  ],

                                ),

                          ),

                    );


            },

          ),

    );

  }

}
