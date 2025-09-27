import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'feedback_detail_page.dart';
import 'feedback_all_page.dart';

class ManageFeedbackPage extends StatefulWidget {
  final String jobId;
  final String jobName;

  const ManageFeedbackPage({
    super.key,
    required this.jobId,
    required this.jobName,
  });

  @override
  State<ManageFeedbackPage> createState() => _ManageFeedbackPageState();
}

class _ManageFeedbackPageState extends State<ManageFeedbackPage> {
  bool isLoading = true;
  List<_CompletedUser> items = [];

  @override
  void initState() {
    super.initState();
    _loadCompletedUsers();
  }

  Future<void> _loadCompletedUsers() async {
    try {
      final paySnap = await FirebaseFirestore.instance
          .collection('payments')
          .where('jobId', isEqualTo: widget.jobId)
          .get();

      final List<_CompletedUser> tmp = [];
      final currentUserId = FirebaseAuth.instance.currentUser?.uid;

      for (final doc in paySnap.docs) {
        final data = doc.data();
        final userId = data['payeeId'] as String?;

        if (userId == null) continue;

        // ✅ load user info
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .get();

        final userData = userDoc.data() ?? {};
        final name = userData['fullName'] ?? 'Unknown';
        final email = userData['email'] ?? '-';
        final profileImage = userData['profileImage'];

        // ✅ check kalau feedback dah diberi
        bool alreadyGiven = false;
        if (currentUserId != null) {
          final existing = await FirebaseFirestore.instance
              .collection('feedbacks')
              .where('jobId', isEqualTo: widget.jobId)
              .where('toUserId', isEqualTo: userId)
              .where('fromUserId', isEqualTo: currentUserId)
              .limit(1)
              .get();
          alreadyGiven = existing.docs.isNotEmpty;
        }

        tmp.add(
          _CompletedUser(
            applicationId: doc.id, // pakai payment doc id instead
            userId: userId,
            name: name,
            email: email,
            profileImage: profileImage,
            feedbackGiven: alreadyGiven,
          ),
        );
      }

      setState(() {
        items = tmp;
        isLoading = false;
      });
    } catch (e) {
      debugPrint('❌ _loadCompletedUsers error: $e');
      setState(() => isLoading = false);
    }
  }

  void _openFeedbackAll() {
    final toGive = items.where((u) => !u.feedbackGiven).toList();
    if (toGive.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All freelancers already have feedback.')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FeedbackAllPage(
          jobId: widget.jobId,
          jobName: widget.jobName,
          users: toGive, // hanya yg belum dapat feedback
        ),
      ),
    ).then((_) => _loadCompletedUsers());
  }

  void _openFeedbackDetail(_CompletedUser user) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FeedbackDetailPage(
          jobId: widget.jobId,
          jobName: widget.jobName,
          toUserId: user.userId,
          toUserName: user.name,
        ),
      ),
    ).then((_) => _loadCompletedUsers());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        title: Text('Manage Feedback: ${widget.jobName}'),
        backgroundColor: const Color(0xFFA5B299),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? const Center(child: Text('No completed freelancers yet.'))
          : Column(
        children: [
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.group),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFA5B299),
                ),
                onPressed: _openFeedbackAll,
                label: const Text(
                  'Give Feedback to All',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 8),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final u = items[index];
                return Card(
                  margin: const EdgeInsets.symmetric(
                      vertical: 6, horizontal: 4),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.grey[300],
                      backgroundImage: (u.profileImage != null &&
                          u.profileImage!.isNotEmpty)
                          ? NetworkImage(u.profileImage!)
                          : null,
                      child: (u.profileImage == null ||
                          u.profileImage!.isEmpty)
                          ? const Icon(Icons.person,
                          color: Colors.black54)
                          : null,
                    ),
                    title: Text(u.name),
                    subtitle: Text(u.email),
                    trailing: u.feedbackGiven
                        ? const Chip(
                      label: Text(
                        'Submitted',
                        style: TextStyle(color: Colors.white),
                      ),
                      backgroundColor: Colors.green,
                    )
                        : ElevatedButton(
                      onPressed: () => _openFeedbackDetail(u),
                      style: ElevatedButton.styleFrom(
                          backgroundColor:
                          const Color(0xFFA5B299)),
                      child: const Text('Give Feedback'),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CompletedUser {
  final String applicationId;
  final String userId;
  final String name;
  final String email;
  final String? profileImage;
  final bool feedbackGiven;

  _CompletedUser({
    required this.applicationId,
    required this.userId,
    required this.name,
    required this.email,
    required this.profileImage,
    required this.feedbackGiven,
  });
}
