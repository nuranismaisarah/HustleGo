// lib/screens/chat_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/message.dart';

class ChatScreen extends StatefulWidget {
  /// You may pass an existing chatId OR leave it empty.
  final String chatId;
  final String otherUserName;
  final String receiverId;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.otherUserName,
    required this.receiverId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _auth = FirebaseAuth.instance;
  final _messageController = TextEditingController();

  String? _profileImageUrl;
  String? _chatId; // actual chatId used
  bool _chatReady = false;
  Stream<QuerySnapshot>? _messagesStream;

  @override
  void initState() {
    super.initState();
    _prepareChat();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  // Generate chat id consistently (lexicographic sort)
  String _generateChatId(String a, String b) {
    final list = [a, b]..sort();
    return '${list[0]}_${list[1]}';
  }

  Future<void> _prepareChat() async {
    final user = _auth.currentUser;
    if (user == null) {
      // Not logged in (shouldn't happen in your app), but guard anyway
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please login to chat.')),
        );
        Navigator.pop(context);
      }
      return;
    }

    try {
      // Prefer passed chatId if it exists in Firestore; otherwise compute canonical id
      final candidateId = widget.chatId.trim();
      final computedId = _generateChatId(user.uid, widget.receiverId);
      String chosenId = computedId;

      if (candidateId.isNotEmpty) {
        final candidateSnap = await FirebaseFirestore.instance.collection('chats').doc(candidateId).get();
        if (candidateSnap.exists) {
          chosenId = candidateId;
        } else {
          // if candidate doesn't exist, use canonical computed id (to avoid duplicates)
          chosenId = computedId;
        }
      } else {
        chosenId = computedId;
      }

      final chatRef = FirebaseFirestore.instance.collection('chats').doc(chosenId);
      final chatSnap = await chatRef.get();

      if (!chatSnap.exists) {
        // create chat doc (must include participants to pass your Firestore rules)
        await chatRef.set({
          'participants': [user.uid, widget.receiverId],
          'lastMessage': '',
          'lastMessageTime': FieldValue.serverTimestamp(),
          // initial unread counters set to 0
          'unread_${widget.receiverId}': 0,
          'unread_${user.uid}': 0,
        });
      } else {
        // ensure participants contains both IDs (in case older data malformed)
        final data = chatSnap.data();
        if (data == null || data['participants'] == null || !(data['participants'] is List)) {
          await chatRef.update({'participants': [user.uid, widget.receiverId]});
        } else {
          final parts = List<String>.from(data['participants']);
          bool changed = false;
          if (!parts.contains(user.uid)) { parts.add(user.uid); changed = true; }
          if (!parts.contains(widget.receiverId)) { parts.add(widget.receiverId); changed = true; }
          if (changed) await chatRef.update({'participants': parts});
        }
      }

      // mark as read (since user opens this chat)
      final key = 'unread_${user.uid}';
      await chatRef.set({key: 0}, SetOptions(merge: true));

      // ready - set local state
      if (mounted) {
        setState(() {
          _chatId = chosenId;
          _chatReady = true;
          _messagesStream = chatRef.collection('messages').orderBy('timestamp', descending: true).snapshots();
        });
      }

      // fetch receiver profile (image)
      _fetchReceiverProfile();
    } catch (e, st) {
      debugPrint('❌ _prepareChat error: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to open chat: $e')),
        );
        Navigator.pop(context);
      }
    }
  }

  Future<void> _fetchReceiverProfile() async {
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(widget.receiverId).get();
      if (doc.exists && mounted) {
        final data = doc.data();
        setState(() {
          _profileImageUrl = (data?['profileImage'] ?? '') as String;
        });
      }
    } catch (e) {
      debugPrint('❌ _fetchReceiverProfile: $e');
    }
  }

  Future<void> _sendMessage() async {
    final raw = _messageController.text.trim();
    if (raw.isEmpty) return;

    final user = _auth.currentUser;
    if (user == null) return;
    if (!_chatReady || _chatId == null) {
      // safety: ensure chat ready
      await _prepareChat();
      if (!_chatReady || _chatId == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chat not ready yet')));
        return;
      }
    }

    final chatRef = FirebaseFirestore.instance.collection('chats').doc(_chatId);
    final msgText = raw;

    try {
      // update lastMessage & unread counters atomically (update or set)
      await chatRef.update({
        'lastMessage': msgText,
        'lastMessageTime': FieldValue.serverTimestamp(),
        // increment unread for receiver, reset unread for me
        'unread_${widget.receiverId}': FieldValue.increment(1),
        'unread_${user.uid}': 0,
      });

      // add to messages subcollection
      await chatRef.collection('messages').add({
        'senderId': user.uid,
        'text': msgText,
        'timestamp': FieldValue.serverTimestamp(),
      });

      _messageController.clear();
    } catch (e) {
      debugPrint('❌ _sendMessage error: $e');
      // If update failed because doc didn't exist, try to create then send
      try {
        await chatRef.set({
          'participants': [user.uid, widget.receiverId],
          'lastMessage': msgText,
          'lastMessageTime': FieldValue.serverTimestamp(),
          'unread_${widget.receiverId}': 1,
          'unread_${user.uid}': 0,
        });
        await chatRef.collection('messages').add({
          'senderId': user.uid,
          'text': msgText,
          'timestamp': FieldValue.serverTimestamp(),
        });
        _messageController.clear();
      } catch (e2) {
        debugPrint('❌ retry _sendMessage also failed: $e2');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to send message: $e2')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.otherUserName;

    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFA5B299),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: Colors.grey[300],
              backgroundImage: (_profileImageUrl != null && _profileImageUrl!.isNotEmpty)
                  ? NetworkImage(_profileImageUrl!)
                  : null,
              child: (_profileImageUrl == null || _profileImageUrl!.isEmpty)
                  ? const Icon(Icons.person, color: Colors.grey)
                  : null,
            ),
            const SizedBox(width: 10),
            Text(title, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      body: Column(
        children: [
          // Messages area
          Expanded(
            child: !_chatReady
                ? const Center(child: CircularProgressIndicator())
                : StreamBuilder<QuerySnapshot>(
              stream: _messagesStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(child: Text('No messages yet. Start the chat!'));
                }

                final messages = docs.map((d) => Message.fromDoc(d)).toList();

                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(10),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isMe = message.senderId == _auth.currentUser?.uid;
                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.symmetric(vertical: 5),
                        constraints: const BoxConstraints(maxWidth: 250),
                        decoration: BoxDecoration(
                          color: isMe ? Colors.green[100] : Colors.grey[300],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(message.text),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // Input area
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            color: Colors.white,
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(hintText: 'Type a message', border: InputBorder.none),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.send),
                    onPressed: _sendMessage,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
