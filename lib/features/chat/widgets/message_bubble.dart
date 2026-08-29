import 'package:flutter/material.dart';


class MessageBubble extends StatelessWidget {

  final String text;
  final bool mine;


  const MessageBubble({

    super.key,

    required this.text,
    required this.mine,

  });


  @override
  Widget build(BuildContext context){

    return Align(

      alignment:
      mine
          ? Alignment.centerRight
          : Alignment.centerLeft,


      child:
      Card(

        child:
        Padding(

          padding:
          const EdgeInsets.all(12),


          child:
          Text(
            text,
          ),

        ),

      ),

    );

  }

}
