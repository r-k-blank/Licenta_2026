import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/notification_repository.dart';
import 'package:my_atlas/features/social/data/datasources/notification_api_service.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../../../core/constants/app_colors.dart';


class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<NotificationRepository>();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Notifications",
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
      ),
      body: StreamBuilder<List<NotificationModel>>(
        stream: repo.getNotifications(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());

          final notifications = snapshot.data!;
          if (notifications.isEmpty)
            return const Center(child: Text("No notifications yet."));

          return ListView.builder(
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final notification = notifications[index];

              final type = notification.type;
              final fromName = notification.fromName;
              final message = notification.message;
              final fromId = notification.fromId;
              final timestamp = notification.createdAt;
              final actionStatus = notification.status;

              return Container(
                color: notification.isRead
                    ? Colors.white
                    : Colors.blue.withOpacity(0.05),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundImage: notification.fromPhoto != null
                        ? NetworkImage(notification.fromPhoto!)
                        : null,
                    child: notification.fromPhoto == null ? Text(fromName[0]) : null,
                  ),
                  title: RichText(
                    text: TextSpan(
                      style: const TextStyle(color: Colors.black, fontSize: 14),
                      children: [
                        TextSpan(
                          text: fromName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        TextSpan(text: " $message"),
                      ],
                    ),
                  ),
                  subtitle: Text(
                    timeago.format(timestamp),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),

                  // ZONA DE ACȚIUNE
                  trailing: type == 'follow_request'
                      ? SizedBox(
                          width: 110,
                          child: actionStatus == null
                              // 1. Dacă nu am ales încă -> Arată Butoane
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    IconButton(
                                      icon: const Icon(
                                        Icons.check,
                                        color: Colors.green,
                                      ),
                                      onPressed: () {
                                        repo.acceptFollowRequest(
                                          fromId,
                                          notification.id,
                                        );
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.close,
                                        color: Colors.red,
                                      ),
                                      onPressed: () {
                                        repo.declineFollowRequest(
                                          fromId,
                                          notification.id,
                                        );
                                      },
                                    ),
                                  ],
                                )
                              // 2. Dacă am ales -> Arată Text
                              : Center(
                                  child: Text(
                                    actionStatus == 'accepted'
                                        ? "Accepted"
                                        : "Declined",
                                    style: TextStyle(
                                      color: actionStatus == 'accepted'
                                          ? Colors.green
                                          : Colors.red,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                        )
                      : null,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
