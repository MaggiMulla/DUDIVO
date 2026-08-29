import '../models/dudie_topic.dart';


class DudieTopics {


  static final List<DudieTopic> all = [

    DudieTopic(

      id: '1',

      title:
          'Daily Question',

      content:
          'What is one thing that made you happy today?',

      type:
          DudiePostType.topic,

      createdAt:
          DateTime.now(),

      active:
          true,

    ),


    DudieTopic(

      id: '2',

      title:
          'Growth',

      content:
          'What is a skill you want to learn?',

      type:
          DudiePostType.topic,

      createdAt:
          DateTime.now(),

      active:
          true,

    ),


    DudieTopic(

      id: '3',

      title:
          'DUDIVO Community',

      content:
          'Respect everyone and keep conversations positive.',

      type:
          DudiePostType.guideline,

      createdAt:
          DateTime.now(),

      active:
          true,

    ),

  ];

}
