import 'package:flutter/material.dart';


class AppLogo extends StatelessWidget {

  final double size;


  const AppLogo({

    super.key,

    this.size = 80,

  });


  @override
  Widget build(BuildContext context){

    return CircleAvatar(

      radius:
      size / 2,


      child:
      Text(

        'D',

        style:
        TextStyle(

          fontSize:
          size / 2,

          fontWeight:
          FontWeight.bold,

        ),

      ),

    );

  }

}
