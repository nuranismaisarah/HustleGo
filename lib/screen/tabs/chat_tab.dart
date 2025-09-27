// lib/screens/chat_tab.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../chat_screen.dart';
import 'chatbot_screen.dart';

class ChatTab extends StatelessWidget {
  const ChatTab({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return const Center(child: Text("Please login to see chats."));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF8F9984),
        title: Row(
          children: const [
            Icon(Icons.chat, color: Colors.black),
            SizedBox(width: 8),
            Text('Chat', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      body: Column(
        children: [
          // AI Assistant
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.blueAccent,
              child: Icon(Icons.smart_toy, color: Colors.white),
            ),
            title: const Text('Chat with AI Assistant'),
            subtitle: const Text('Ask job-related questions'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                  builder: (context) => const ChatbotScreen(),
              ),
              );
            },
          ),

          const Divider(),

          // Expanded supaya chat list penuh bawah
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('chats')
                  .where('participants', arrayContains: currentUser.uid)
                  .orderBy('lastMessageTime', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final chats = snapshot.data?.docs ?? [];
                if (chats.isEmpty) {
                  return const Center(child: Text("No chats yet."));
                }

                return ListView.separated(
                  itemCount: chats.length,
                  separatorBuilder: (context, index) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final chatDoc = chats[index];
                    final data = chatDoc.data() as Map<String, dynamic>? ?? {};

                    if (!data.containsKey('lastMessageTime')) {
                      return const SizedBox.shrink();
                    }
                    final participants = (data['participants'] is List)
                        ? List<String>.from(data['participants'])
                        : <String>[];
                    final currentUid = currentUser.uid;

                    final otherUserId =
                    participants.firstWhere((id) => id != currentUid, orElse: () => '');
                    if (otherUserId.isEmpty) {
                      return const ListTile(title: Text('Invalid chat participants'));
                    }

                    return FutureBuilder<DocumentSnapshot>(
                      future: FirebaseFirestore.instance.collection('users').doc(otherUserId).get(),
                      builder: (context, userSnapshot) {
                        if (userSnapshot.connectionState == ConnectionState.waiting) {
                          return const ListTile(title: Text('Loading user...'));
                        }
                        if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
                          return const ListTile(title: Text('User not found'));
                        }

                        final user = userSnapshot.data!.data() as Map<String, dynamic>;
                        final name = user['fullName'] ?? 'Unknown';
                        final profileImage = user['profileImage'] ?? '';
                        final lastMsg = data['lastMessage'] ?? '';

                        int unread = 0;
                        final key = 'unread_${currentUid}';
                        if (data.containsKey(key)) {
                          unread = (data[key] as int?) ?? 0;
                        }

                        final chatId = chatDoc.id;

                        return ListTile(
                          leading: CircleAvatar(
                            radius: 24,
                            backgroundColor: Colors.grey[300],
                            backgroundImage: (profileImage.isNotEmpty) ? NetworkImage(profileImage) : null,
                            child: (profileImage.isEmpty)
                                ? const Icon(Icons.person, color: Colors.grey)
                                : null,
                          ),
                          title: Text(name),
                          subtitle: Text(lastMsg),
                          trailing: unread > 0
                              ? CircleAvatar(
                            backgroundColor: Colors.red,
                            radius: 10,
                            child: Text(
                              '$unread',
                              style: const TextStyle(color: Colors.white, fontSize: 12),
                            ),
                          )
                              : null,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ChatScreen(
                                  chatId: chatId,
                                  otherUserName: name,
                                  receiverId: otherUserId,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
