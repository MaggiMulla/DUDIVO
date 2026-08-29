import 'dart:io';

import 'package:flutter/material.dart';


class ProfileHeader extends StatelessWidget {

  final String name;
  final String username;
  final String? profileImagePath;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;


  const ProfileHeader({

    super.key,

    required this.name,
    required this.username,
    this.profileImagePath,
    this.onTap,
    this.onLongPress,

  });


  @override
  Widget build(BuildContext context){

    final hasImage =
        profileImagePath != null &&
        profileImagePath!.trim().isNotEmpty &&
        File(profileImagePath!).existsSync();


    return Column(

      children:[

        GestureDetector(

          onTap: onTap,

          onLongPress: onLongPress,

          child: CircleAvatar(

            radius: 50,

            backgroundImage:
                hasImage
                    ? FileImage(
                        File(profileImagePath!),
                      )
                    : null,

            child:
                hasImage
                    ? null
                    : Text(
                        name.trim().isEmpty
                            ? ''
                            : name.trim()[0].toUpperCase(),

                        style:
                            const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                            ),
                      ),

          ),

        ),


        const SizedBox(
          height: 12,
        ),


        Text(
          name,
          style:
              Theme.of(context)
                  .textTheme
                  .titleLarge,
        ),


        Text(
          username,
        ),

      ],

    );

  }

}
