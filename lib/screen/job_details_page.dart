// job_details_page.dart (Payment removed)
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'chat_screen.dart';
import 'tabs/creator_view_profile.dart';

class JobDetailsPage extends StatefulWidget {
  final DocumentSnapshot job;

  const JobDetailsPage({Key? key, required this.job}) : super(key: key);

  @override
  State<JobDetailsPage> createState() => _JobDetailsPageState();
}

class _JobDetailsPageState extends State<JobDetailsPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  bool isOwner = false;
  bool hasApplied = false;
  String posterName = 'Unknown User';

  @override
  void initState() {
    super.initState();
    checkOwnershipAndApplication();
    fetchPosterName();
  }

  Future<void> checkOwnershipAndApplication() async {
    final currentUser = _auth.currentUser;
    final jobData = widget.job.data() as Map<String, dynamic>;
    final jobId = widget.job.id;

    if (currentUser == null) return;

    setState(() {
      isOwner = jobData['userId'] == currentUser.uid;
    });

    final query = await FirebaseFirestore.instance
        .collection('applications')
        .where('jobId', isEqualTo: jobId)
        .where('userId', isEqualTo: currentUser.uid)
        .get();

    if (query.docs.isNotEmpty) {
      setState(() {
        hasApplied = true;
      });
    }
  }

  Future<void> fetchPosterName() async {
    final jobData = widget.job.data() as Map<String, dynamic>;
    String? userId = jobData['userId'];

    if (userId != null && userId.isNotEmpty) {
      userId = userId.trim();
      try {
        final userDoc = await FirebaseFirestore.instance.collection('users').doc(userId).get();
        final userData = userDoc.data();

        if (userData != null && userData.containsKey('fullName')) {
          setState(() {
            posterName = userData['fullName'] ?? 'Unknown User';
          });
        }
      } catch (e) {
        print("❌ Error fetching poster name: $e");
      }
    }
  }

  Future<void> applyForJob() async {
    final currentUser = _auth.currentUser;
    final jobId = widget.job.id;

    if (currentUser == null) return;

    // Check role
    final userDoc = await FirebaseFirestore.instance.collection('users').doc(currentUser.uid).get();

    if (!userDoc.exists || userDoc['role'] != 'freelancer') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only freelancers can apply for jobs.')),
      );
      return;
    }

    // Check if already applied
    final query = await FirebaseFirestore.instance
        .collection('applications')
        .where('jobId', isEqualTo: jobId)
        .where('userId', isEqualTo: currentUser.uid)
        .get();

    if (query.docs.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You have already applied for this job.')),
      );
      return;
    }

    // Insert application
    final jobData = widget.job.data() as Map<String, dynamic>;
    final jobOwnerId = jobData['userId'];
    final jobTitle = jobData['jobName'] ?? 'a job';

    try {
      await FirebaseFirestore.instance.collection('applications').add({
        'jobId': jobId,
        'userId': currentUser.uid,
        'appliedAt': FieldValue.serverTimestamp(),
        'status': 'pending',
      });

      if (jobOwnerId != currentUser.uid) {
        await FirebaseFirestore.instance.collection('notifications').add({
          'userId': jobOwnerId,
          'message':
          '${currentUser.displayName ?? 'Someone'} has applied for your job "$jobTitle".',
          'timestamp': Timestamp.now(),
          'seen': false,
        });
      }

      setState(() {
        hasApplied = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Application submitted successfully!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to apply: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job.data() as Map<String, dynamic>;

    final jobName = job['jobName'] ?? 'Unnamed';
    final category = job['category'] ?? 'Unknown';
    final experience = job['experience'] ?? '-';
    final city = job['city'] ?? '-';
    final state = job['state'] ?? '-';
    final salary = job['salary'] ?? '0';
    final salaryType = job['salaryType'] ?? '/day';
    final startDate = (job['startDate'] as Timestamp?)?.toDate();
    final endDate = (job['endDate'] as Timestamp?)?.toDate();
    final startTime = job['startTime'] ?? 'N/A';
    final endTime = job['endTime'] ?? 'N/A';
    final isCompleted = (job['status'] ?? '') == 'completed';

    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFA5B299),
        title: const Text('Job Details'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.grey.shade300, blurRadius: 6, offset: const Offset(2, 2))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Text(jobName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFFA5B299)))),
              const SizedBox(height: 10),
              Center(
                child: InkWell(
                  onTap: () {
                    final jobData = widget.job.data() as Map<String, dynamic>;
                    final creatorId = jobData['userId'];

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => CreatorViewProfile(userId: creatorId),
                      ),
                    );
                  },
                  child: Text(
                    'Posted by: $posterName',
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.blue,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
              _buildDetailRow(Icons.category, 'Category', category),
              _buildDetailRow(Icons.badge, 'Experience', experience),
              _buildDetailRow(Icons.location_on, 'Location', '$city, $state'),
              _buildDetailRow(
                Icons.calendar_today,
                'Date',
                startDate != null && endDate != null ? '${DateFormat('dd MMM yyyy').format(startDate)} - ${DateFormat('dd MMM yyyy').format(endDate)}' : 'N/A',
              ),
              _buildDetailRow(Icons.access_time, 'Time', '$startTime - $endTime'),
              _buildDetailRow(Icons.attach_money, 'Salary', 'RM $salary $salaryType'),
              const SizedBox(height: 30),
              Center(
                child: isOwner
                    ? const Text('You posted this job.', style: TextStyle(fontSize: 16, color: Colors.grey))
                    : Column(
                  children: [
                    if (!isCompleted && !hasApplied)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFA5B299),
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: applyForJob,
                        child: const Text('Apply'),
                      )
                    else if (hasApplied)
                      const Text('You have already applied.', style: TextStyle(fontSize: 16, color: Colors.grey))
                    else if (isCompleted)
                        const Text('This job has been completed.', style: TextStyle(fontSize: 16, color: Colors.grey)),
                    const SizedBox(height: 16),
                    Container(
                      width: MediaQuery.of(context).size.width * 0.8,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final sortedIds = [_auth.currentUser!.uid, job['userId']]..sort();
                          final chatId = sortedIds.join('_');

                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChatScreen(
                                chatId: chatId,
                                otherUserName: posterName,
                                receiverId: job['userId'],
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text('Chat with Job Creator'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueGrey,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 10),
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
