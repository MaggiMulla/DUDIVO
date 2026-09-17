import 'package:flutter/material.dart';


class SettingsTile extends StatelessWidget {

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;


  const SettingsTile({

    super.key,

    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,

  });



  @override
  Widget build(BuildContext context){

    return ListTile(

      leading:
      Icon(
        icon,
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

    );

  }

}
