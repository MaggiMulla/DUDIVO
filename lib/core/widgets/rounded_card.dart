import 'package:flutter/material.dart';


class RoundedCard extends StatelessWidget {

  final Widget child;


  const RoundedCard({

    super.key,

    required this.child,

  });


  @override
  Widget build(BuildContext context){

    return Card(

      elevation:
      1,

      shape:
      RoundedRectangleBorder(

        borderRadius:
        BorderRadius.circular(
          16,
        ),

      ),


      child:
      child,

    );

  }

}
