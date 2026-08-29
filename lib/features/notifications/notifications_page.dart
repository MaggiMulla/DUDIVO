import 'package:flutter/material.dart';

import '../../core/services/notification_service.dart';


class NotificationsPage extends StatelessWidget {

  const NotificationsPage({
    super.key,
  });


  @override
  Widget build(BuildContext context){

    final items =
        NotificationService.notifications;


    return Scaffold(

      appBar:
      AppBar(
        title:
        const Text(
          'Notifications',
        ),
      ),


      body:

      items.isEmpty

      ? const Center(
          child:
          Text(
            'No notifications',
          ),
        )


      :

      ListView.builder(

        itemCount:
        items.length,


        itemBuilder:
        (context,index){

          return ListTile(

            leading:
            const Icon(
              Icons.notifications,
            ),

            title:
            Text(
              items[index],
            ),

          );

        },

      ),

    );

  }

}
