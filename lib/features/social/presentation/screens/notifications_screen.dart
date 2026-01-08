import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/notification_repository.dart';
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
      body: StreamBuilder<QuerySnapshot>(
        stream: repo.getNotifications(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());

          final docs = snapshot.data!.docs;
          if (docs.isEmpty)
            return const Center(child: Text("No notifications yet."));

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index]; // Avem nevoie de ID-ul documentului
              final data = doc.data() as Map<String, dynamic>;

              final type = data['type'];
              final fromName = data['fromName'] ?? 'Unknown';
              final message = data['message'] ?? '';
              final fromId = data['fromId'];
              final timestamp = (data['timestamp'] as Timestamp?)?.toDate();

              // Verificăm statusul acțiunii (pt cereri)
              final actionStatus =
                  data['status']; // 'accepted', 'declined', null

              return Container(
                color: (data['isRead'] ?? false)
                    ? Colors.white
                    : Colors.blue.withOpacity(0.05),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundImage: data['fromPhoto'] != null
                        ? NetworkImage(data['fromPhoto'])
                        : null,
                    child: data['fromPhoto'] == null ? Text(fromName[0]) : null,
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
                    timestamp != null ? timeago.format(timestamp) : 'Just now',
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
                                          doc.id,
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
                                          doc.id,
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
