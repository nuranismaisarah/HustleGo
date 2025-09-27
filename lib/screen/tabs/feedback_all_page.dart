import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FeedbackAllPage extends StatefulWidget {
  final String jobId;
  final String jobName;
  final List users; // ✅ ambil direct dari ManageFeedbackPage

  const FeedbackAllPage({
    super.key,
    required this.jobId,
    required this.jobName,
    required this.users,
  });

  @override
  State<FeedbackAllPage> createState() => _FeedbackAllPageState();
}

class _FeedbackAllPageState extends State<FeedbackAllPage> {
  int currentIndex = 0;
  int _rating = 0;
  String _comment = '';
  String? _selectedFeedback;

  final List<String> defaultFeedbacks = [
    'Excellent',
    'Good',
    'Ok',
    'Bad',
  ];

  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submitFeedback() async {
    if (_comment.trim().isEmpty || _rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please provide both rating and comment.')),
      );
      return;
    }

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      final user = widget.users[currentIndex];
      final toUserId = user.userId;

      // check kalau feedback dah pernah diberi
      final existingFeedback = await FirebaseFirestore.instance
          .collection('feedbacks')
          .where('jobId', isEqualTo: widget.jobId)
          .where('toUserId', isEqualTo: toUserId)
          .where('fromUserId', isEqualTo: currentUser!.uid)
          .limit(1)
          .get();

      if (existingFeedback.docs.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Feedback already submitted for this user.')),
        );
        _next();
        return;
      }

      await FirebaseFirestore.instance.collection('feedbacks').add({
        'fromUserId': currentUser.uid,
        'toUserId': toUserId,
        'jobId': widget.jobId,
        'jobTitle': widget.jobName,
        'rating': _rating,
        'comment': _comment.trim(),
        'timestamp': Timestamp.now(),
      });

      await FirebaseFirestore.instance.collection('notifications').add({
        'userId': toUserId,
        'jobId': widget.jobId,
        'type': 'feedback_received',
        'message': 'You received feedback for "${widget.jobName}"',
        'rating': _rating,
        'comment': _comment.trim(),
        'timestamp': Timestamp.now(),
        'seen': false,
      });


      _next();
    } catch (e) {
      debugPrint('❌ submitFeedback error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to submit feedback')),
        );
      }
    }
  }

  void _next() {
    // kalau dah habis semua user → jangan panggil setState lagi
    if (currentIndex + 1 >= widget.users.length) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All feedbacks processed!')),
        );
        Navigator.pop(context);
      }
      return;
    }

    // kalau belum habis → reset state untuk next user
    setState(() {
      _rating = 0;
      _comment = '';
      _controller.clear();
      _selectedFeedback = null;
      currentIndex++;
    });
  }

  void _prev() {
    if (currentIndex == 0) return;
    setState(() {
      _rating = 0;
      _comment = '';
      _controller.clear();
      _selectedFeedback = null;
      currentIndex--;
    });
  }

  void _skip() {
    _next();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.users.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('No freelancers to give feedback yet.')),
      );
    }

    final user = widget.users[currentIndex];

    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        title: Text('Feedback (${currentIndex + 1}/${widget.users.length})'),
        backgroundColor: const Color(0xFFA5B299),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: Colors.grey[300],
                backgroundImage: (user.profileImage != null &&
                    user.profileImage!.isNotEmpty)
                    ? NetworkImage(user.profileImage!)
                    : null,
                child: (user.profileImage == null ||
                    user.profileImage!.isEmpty)
                    ? const Icon(Icons.person, color: Colors.black54)
                    : null,
              ),
              title: Text(user.name,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600)),
              subtitle: Text(user.email),
            ),
            const SizedBox(height: 12),
            Text('Rate ${user.name}:',
                style: const TextStyle(fontSize: 18)),
            Row(
              children: List.generate(5, (index) {
                return IconButton(
                  icon: Icon(
                    index < _rating ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                  ),
                  onPressed: () {
                    setState(() {
                      _rating = index + 1;
                    });
                  },
                );
              }),
            ),
            const SizedBox(height: 16),
            const Text('Write Feedback:', style: TextStyle(fontSize: 18)),

            // 🔥 Default feedback chips
            Wrap(
              spacing: 8,
              children: defaultFeedbacks.map((f) {
                return ChoiceChip(
                  label: Text(f),
                  selected: _selectedFeedback == f,
                  onSelected: (selected) {
                    setState(() {
                      _selectedFeedback = selected ? f : null;
                      if (selected) {
                        _comment = f;
                        _controller.text = f;
                      } else {
                        _comment = '';
                        _controller.clear();
                      }
                    });
                  },
                );
              }).toList(),
            ),

            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLines: 4,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Enter your feedback...',
              ),
              onChanged: (value) => _comment = value,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _prev,
                    child: const Text('Prev'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _skip,
                    child: const Text('Skip'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _submitFeedback,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFA5B299),
                    ),
                    child: const Text('Submit & Next'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
