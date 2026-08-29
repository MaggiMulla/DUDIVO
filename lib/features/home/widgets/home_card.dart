import 'package:flutter/material.dart';


class HomeCard extends StatelessWidget {

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;


  const HomeCard({

    super.key,

    required this.title,
    required this.subtitle,
    required this.icon,
    this.onTap,

  });


  @override
  Widget build(BuildContext context){

    return Card(

      child:
      ListTile(

        leading:
        CircleAvatar(

          child:
          Icon(
            icon,
          ),

        ),


        title:
        Text(
          title,
        ),


        subtitle:
        Text(
          subtitle,
        ),


        onTap:
        onTap,

      ),

    );

  }

}
