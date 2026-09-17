import 'package:flutter/material.dart';


class HomeAction extends StatelessWidget {

  final IconData icon;
  final String label;
  final VoidCallback onTap;


  const HomeAction({

    super.key,

    required this.icon,
    required this.label,
    required this.onTap,

  });


  @override
  Widget build(BuildContext context){

    return FilledButton.icon(

      icon:
      Icon(
        icon,
      ),


      label:
      Text(
        label,
      ),


      onPressed:
      onTap,

    );

  }

}
