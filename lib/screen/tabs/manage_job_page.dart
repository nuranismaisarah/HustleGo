import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'applicant_list_page.dart';
import 'payment_page.dart';
import 'give_feedback_page.dart';
import 'edit_job_screen.dart';
import 'manage_feedback_page.dart';


class ManageJobPage extends StatefulWidget {
  final String jobId;
  final String jobName;

  const ManageJobPage({
    super.key,
    required this.jobId,
    required this.jobName,
  });

  @override
  State<ManageJobPage> createState() => _ManageJobPageState();
}

class _ManageJobPageState extends State<ManageJobPage> {
  Map<String, dynamic>? jobData;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchJobData();
  }

  Future<void> fetchJobData() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('jobs')
          .doc(widget.jobId)
          .get();

      if (doc.exists) {
        setState(() {
          jobData = doc.data();
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      print("❌ Error fetching job data: $e");
      setState(() => isLoading = false);
    }
  }

  Future<void> markJobAsCompleted() async {
    try {
      await FirebaseFirestore.instance
          .collection('jobs')
          .doc(widget.jobId)
          .update({
        'status': 'completed',
        'completedDate': Timestamp.now(),
      });

      final apps = await FirebaseFirestore.instance
          .collection('applications')
          .where('jobId', isEqualTo: widget.jobId)
          .where('status', isEqualTo: 'approved')
          .get();

      for (var doc in apps.docs) {
        await doc.reference.update({
          'status': 'completed',
          'completedAt': Timestamp.now(),
          'paymentStatus': 'unpaid'
        });
      }

      for (var doc in apps.docs) {
        final userId = doc['userId'];
        await FirebaseFirestore.instance.collection('notifications').add({
          'userId': userId,
          'message':
          'Your work for ${jobData?['jobName'] ?? 'the job'} has been marked as completed. You can now receive payment.',
          'timestamp': Timestamp.now(),
          'seen': false,
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Job marked as completed!')),
      );
    } catch (e) {
      print("❌ Error completing job: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to complete job')),
      );
    }
  }

  Future<void> deleteJob() async {
    try {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Delete Job'),
          content: const Text(
              'Are you sure you want to delete this job? This will remove all applications and notifications related.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child:
              const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );

      if (confirm != true) return;

      // Delete all applications
      final apps = await FirebaseFirestore.instance
          .collection('applications')
          .where('jobId', isEqualTo: widget.jobId)
          .get();
      for (var doc in apps.docs) {
        await doc.reference.delete();
      }

      // Delete related notifications
     // final notifs = await FirebaseFirestore.instance
     //     .collection('notifications')
     //     .where('message',
     //     isGreaterThanOrEqualTo: 'Your work for ${widget.jobName}')
     //     .get();
     // for (var doc in notifs.docs) {
     //   await doc.reference.delete();
     // }

      // Delete job
      await FirebaseFirestore.instance.collection('jobs').doc(widget.jobId).delete();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Job deleted successfully!')),
      );
      Navigator.pop(context); // Back to previous page
    } catch (e) {
      print("❌ Error deleting job: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to delete job')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (jobData == null) {
      return const Scaffold(
        body: Center(child: Text('Job not found')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        title: Text('Manage: ${jobData!['jobName'] ?? 'Untitled Job'}'),
        backgroundColor: const Color(0xFFA5B299),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // View Applicants
          Card(
            shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: const Icon(Icons.people, color: Color(0xFFA5B299)),
              title: const Text("View Applicants"),
              subtitle: const Text("Approve, reject, or chat with applicants"),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ApplicantListPage(jobId: widget.jobId),
                  ),
                );
              },
            ),
          ),
          // Pay Freelancer
          Card(
            shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: const Icon(Icons.payment, color: Color(0xFFA5B299)),
              title: const Text("Pay Salary"),
              subtitle: const Text("Pay single or all completed freelancers"),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PaymentPage(jobId: widget.jobId),
                  ),
                );
              },
            ),
          ),
          // Give Feedback
          // Give Feedback
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: const Icon(Icons.feedback, color: Color(0xFFA5B299)),
              title: const Text("Give Feedback"),
              subtitle: const Text("Rate and review freelancers"),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ManageFeedbackPage(
                      jobId: widget.jobId,
                      jobName: widget.jobName,
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 10),
          // Edit Job (Card)
          Card(
            shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: const Icon(Icons.edit, color: Colors.green),
              title: const Text("Edit Job"),
              subtitle: const Text("Modify job details"),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditJobScreen(jobId: widget.jobId),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          // Delete Job (Card)
          Card(
            shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text("Delete Job"),
              subtitle: const Text("Permanently remove this job"),
              onTap: deleteJob,
            ),
          ),
        ],
      ),

      // Complete Job button
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFFA5B299),
        icon: const Icon(Icons.check_circle, color: Colors.white),
        label: const Text(
          "Complete Job",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        onPressed: markJobAsCompleted,
      ),
    );
  }
}
