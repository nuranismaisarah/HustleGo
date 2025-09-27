import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class GiveFeedbackPage extends StatefulWidget {
  final String jobId;

  const GiveFeedbackPage({super.key, required this.jobId});

  @override
  State<GiveFeedbackPage> createState() => _GiveFeedbackPageState();
}

class _GiveFeedbackPageState extends State<GiveFeedbackPage> {
  List<DocumentSnapshot> approvedApplicants = [];
  int currentIndex = 0;
  int _rating = 0;
  String _comment = '';
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadApprovedApplicants();
  }

  Future<void> loadApprovedApplicants() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('applications')
          .where('jobId', isEqualTo: widget.jobId)
          .where('status', isEqualTo: 'completed') // hanya completed
          .get();

      setState(() {
        approvedApplicants = snapshot.docs;
        isLoading = false;
      });
    } catch (e) {
      print("❌ Error fetching applicants: $e");
      setState(() => isLoading = false);
    }
  }

  Future<void> submitFeedback() async {
    if (_comment.trim().isEmpty || _rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please provide both rating and comment.')),
      );
      return;
    }

    final currentUser = FirebaseAuth.instance.currentUser;
    final toUserId = approvedApplicants[currentIndex]['userId'];

    // check if feedback already exists
    final existingFeedback = await FirebaseFirestore.instance
        .collection('feedbacks')
        .where('jobId', isEqualTo: widget.jobId)
        .where('toUserId', isEqualTo: toUserId)
        .where('fromUserId', isEqualTo: currentUser!.uid)
        .get();

    if (existingFeedback.docs.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Feedback already submitted for this user.')),
      );
      nextApplicant();
      return;
    }

    // get job title
    final jobSnapshot = await FirebaseFirestore.instance
        .collection('jobs')
        .doc(widget.jobId)
        .get();
    final jobData = jobSnapshot.data();
    final jobTitle = jobData != null ? jobData['jobName'] ?? 'Untitled Job' : 'Untitled Job';

    // submit feedback
    await FirebaseFirestore.instance.collection('feedbacks').add({
      'fromUserId': currentUser.uid,
      'toUserId': toUserId,
      'jobId': widget.jobId,
      'jobTitle': jobTitle,
      'rating': _rating,
      'comment': _comment.trim(),
      'timestamp': Timestamp.now(),
    });

    nextApplicant();
  }

  void nextApplicant() {
    setState(() {
      _rating = 0;
      _comment = '';
      currentIndex++;
    });

    if (currentIndex >= approvedApplicants.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All feedbacks submitted!')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (approvedApplicants.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('No freelancers to give feedback yet.')),
      );
    }

    final applicant = approvedApplicants[currentIndex];
    final toUserId = applicant['userId'];

    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('users').doc(toUserId).get(),
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
          return const Scaffold(body: Center(child: Text('User not found')));
        }

        final userData = userSnapshot.data!.data() as Map<String, dynamic>;
        final name = userData['fullName'] ?? 'Unknown';

        return Scaffold(
          appBar: AppBar(
            title: Text('Feedback for $name'),
            backgroundColor: const Color(0xFFA5B299),
          ),
          body: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Rate $name:', style: const TextStyle(fontSize: 18)),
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
                const SizedBox(height: 20),
                const Text('Write Feedback:', style: TextStyle(fontSize: 18)),
                TextField(
                  maxLines: 4,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'Enter your feedback...',
                  ),
                  onChanged: (value) {
                    _comment = value;
                  },
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: submitFeedback,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFA5B299),
                  ),
                  child: const Text('Submit & Next'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
