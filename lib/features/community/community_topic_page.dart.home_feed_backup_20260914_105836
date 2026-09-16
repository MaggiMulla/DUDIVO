import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/community_topic.dart';


class CommunityTopicPage extends StatefulWidget {

  final CommunityTopic topic;


  const CommunityTopicPage({

    super.key,

    required this.topic,

  });


  @override
  State<CommunityTopicPage> createState() =>
      _CommunityTopicPageState();

}


class _CommunityTopicPageState
    extends State<CommunityTopicPage> {


  final repository =
      AppRepository.instance;


  final controller =
      TextEditingController();


  Future<void> addComment() async {


    if(controller.text.trim().isEmpty) {
      return;
    }


    await repository.addCommunityComment(

      topicId:
          widget.topic.id,

      text:
          controller.text.trim(),

    );


    controller.clear();


    setState((){});

  }


  @override
  Widget build(BuildContext context) {

    final comments =
        repository.getCommentsForTopic(
          widget.topic.id,
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Topic'),
      ),

      body: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [

            Text(
              widget.topic.title,
              style:
                  Theme.of(context)
                      .textTheme
                      .headlineSmall,
            ),

            const SizedBox(height: 8),

            Text(
              repository.getUserName(
                widget.topic.creatorId,
              ),
            ),

            Text(
              repository.timeAgo(
                widget.topic.createdAt,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              widget.topic.content,
            ),

            const SizedBox(height: 20),

            Text(
              'Comments (${comments.length})',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),

            Expanded(
              child: ListView.builder(
                itemCount: comments.length,

                itemBuilder: (_, index) {

                  final comment =
                      comments[index];

                  return Card(
                    child: ListTile(
                      title: Text(
                        repository.getUserName(
                          comment.userId,
                        ),
                      ),
                      subtitle:
                          Text(
                            comment.text,
                          ),
                    ),
                  );

                },
              ),
            ),

            TextField(
              controller: controller,

              decoration:
                  const InputDecoration(
                hintText:
                    'Write a comment',
                border:
                    OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 10),

            FilledButton(
              onPressed:
                  addComment,

              child:
                  const Text('Send'),
            ),

          ],
        ),
      ),
    );
  }

}
