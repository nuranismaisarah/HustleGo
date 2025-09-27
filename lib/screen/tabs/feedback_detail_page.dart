import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FeedbackDetailPage extends StatefulWidget {
  final String jobId;
  final String jobName;
  final String toUserId;
  final String toUserName;

  const FeedbackDetailPage({
    super.key,
    required this.jobId,
    required this.jobName,
    required this.toUserId,
    required this.toUserName,
  });

  @override
  State<FeedbackDetailPage> createState() => _FeedbackDetailPageState();
}

class _FeedbackDetailPageState extends State<FeedbackDetailPage> {
  int _rating = 0;
  String _comment = '';
  bool _submitting = false;
  bool _alreadySubmitted = false;

  final List<String> defaultFeedbacks = [
    'Excellent',
    'Good',
    'Ok',
    'Bad',
  ];

  String? _selectedFeedback;

  @override
  void initState() {
    super.initState();
    _checkExisting();
  }

  Future<void> _checkExisting() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) return;

      final existing = await FirebaseFirestore.instance
          .collection('feedbacks')
          .where('jobId', isEqualTo: widget.jobId)
          .where('toUserId', isEqualTo: widget.toUserId)
          .where('fromUserId', isEqualTo: currentUser.uid)
          .limit(1)
          .get();

      setState(() {
        _alreadySubmitted = existing.docs.isNotEmpty;
      });
    } catch (e) {
      debugPrint('❌ checkExisting error: $e');
    }
  }

  Future<void> _submit() async {
    if (_rating == 0 || _comment.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please provide both rating and comment.')),
      );
      return;
    }

    try {
      setState(() => _submitting = true);
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) return;

      // check duplicate again (safety)
      final existing = await FirebaseFirestore.instance
          .collection('feedbacks')
          .where('jobId', isEqualTo: widget.jobId)
          .where('toUserId', isEqualTo: widget.toUserId)
          .where('fromUserId', isEqualTo: currentUser.uid)
          .limit(1)
          .get();

      if (existing.docs.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Feedback already submitted.')),
        );
        setState(() => _submitting = false);
        return;
      }

      await FirebaseFirestore.instance.collection('feedbacks').add({
        'fromUserId': currentUser.uid,
        'toUserId': widget.toUserId,
        'jobId': widget.jobId,
        'jobTitle': widget.jobName,
        'rating': _rating,
        'comment': _comment.trim(),
        'timestamp': Timestamp.now(),
      });

      // 🔔 Tambah notification selepas feedback submit
      await FirebaseFirestore.instance.collection('notifications').add({
        'userId': widget.toUserId, // penerima feedback
        'jobId': widget.jobId,
        'type': 'feedback_received',
        'message': 'You received feedback for "${widget.jobName}"',
        'rating': _rating,
        'comment': _comment.trim(),
        'timestamp': Timestamp.now(),
        'seen': false,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Feedback submitted!')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('❌ submitFeedback error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to submit feedback')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final disabled = _alreadySubmitted;

    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        title: Text('Feedback for ${widget.toUserName}'),
        backgroundColor: const Color(0xFFA5B299),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (disabled)
              const Padding(
                padding: EdgeInsets.only(bottom: 8.0),
                child: Chip(
                  backgroundColor: Colors.green,
                  label: Text('Already submitted',
                      style: TextStyle(color: Colors.white)),
                ),
              ),
            Text('Rate ${widget.toUserName}:', style: const TextStyle(fontSize: 18)),
            Row(
              children: List.generate(5, (index) {
                final starOn = index < _rating;
                return IconButton(
                  icon: Icon(starOn ? Icons.star : Icons.star_border,
                      color: Colors.amber),
                  onPressed: disabled
                      ? null
                      : () {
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
                  onSelected: disabled
                      ? null
                      : (selected) {
                    setState(() {
                      _selectedFeedback = selected ? f : null;
                      if (selected) _comment = f; // auto isi
                    });
                  },
                );
              }).toList(),
            ),

            const SizedBox(height: 12),
            TextField(
              enabled: !disabled,
              maxLines: 4,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Enter your feedback...',
              ),
              controller: TextEditingController(text: _comment)
                ..selection = TextSelection.fromPosition(
                  TextPosition(offset: _comment.length),
                ),
              onChanged: (v) => _comment = v,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: disabled || _submitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFA5B299),
                ),
                child: _submitting
                    ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
                    : const Text('Submit'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

