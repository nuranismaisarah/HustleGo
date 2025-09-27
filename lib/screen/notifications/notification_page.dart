// notification_page.dart (updated)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../tabs/receipt_page.dart'; // adjust path

class NotificationPage extends StatelessWidget {
  const NotificationPage({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text("Please login to see notifications.")),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Notifications"),
        backgroundColor: const Color(0xFFA5B299),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('notifications')
            .where('userId', isEqualTo: currentUser.uid)
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(child: Text("No notifications."));
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              final message = data['message'] ?? 'No message';
              final timestamp = (data['timestamp'] as Timestamp?)?.toDate();
              final seen = data['seen'] ?? false;
              final paymentId = data['paymentId'];

              return ListTile(
                leading: Icon(
                  seen ? Icons.notifications_none : Icons.notifications_active,
                  color: seen ? Colors.grey : Colors.blue,
                ),
                title: Text(message),
                subtitle: timestamp != null ? Text('${timestamp.day}/${timestamp.month}/${timestamp.year} ${timestamp.hour}:${timestamp.minute}') : null,
                tileColor: seen ? Colors.grey[100] : Colors.white,
                onTap: () async {
                  // Mark as read
                  await doc.reference.update({'seen': true});
                  // If this notification has a paymentId, open ReceiptPage
                  if (paymentId != null && paymentId is String && paymentId.isNotEmpty) {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => ReceiptPage(paymentId: paymentId)));
                  } else {
                    // otherwise just show details or nothing
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notification tapped')));
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}
