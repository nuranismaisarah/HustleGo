import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:badges/badges.dart' as badges;

import 'manage_job_page.dart';
import 'add_job_page.dart';
import '../notifications/notification_page.dart';

class CreatedJobsPage extends StatefulWidget {
  const CreatedJobsPage({Key? key}) : super(key: key);

  @override
  State<CreatedJobsPage> createState() => _CreatedJobsPageState();
}

class _CreatedJobsPageState extends State<CreatedJobsPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  int unseenNotifications = 0;

  @override
  void initState() {
    super.initState();
    _getNotificationCount();
  }

  Future<void> _getNotificationCount() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final snapshot = await FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: user.uid)
        .where('seen', isEqualTo: false)
        .get();

    setState(() {
      unseenNotifications = snapshot.docs.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Please login to see your created jobs.')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF8F9984),
        title: const Text(
          'Created Jobs',
          style: TextStyle(color: Colors.black),
        ),
        actions: [
          IconButton(
            icon: badges.Badge(
              showBadge: unseenNotifications > 0,
              badgeContent: Text(
                unseenNotifications.toString(),
                style: const TextStyle(color: Colors.white, fontSize: 10),
              ),
              badgeStyle: const badges.BadgeStyle(badgeColor: Colors.red),
              child: const Icon(Icons.notifications, color: Colors.black),
            ),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationPage()),
              );
              _getNotificationCount();
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('jobs')
            .where('userId', isEqualTo: user.uid)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final jobs = snapshot.data?.docs ?? [];
          if (jobs.isEmpty) {
            return const Center(child: Text('No jobs created yet.'));
          }

          return ListView.builder(
            itemCount: jobs.length,
            itemBuilder: (context, index) {
              final jobDoc = jobs[index];
              final job = jobDoc.data() as Map<String, dynamic>;
              final jobId = jobDoc.id;

              final jobName = job['jobName'] ?? 'Unnamed';
              final category = job['category'] ?? 'Unknown';
              final experience = job['experience'] ?? '-';
              final city = job['city'] ?? '-';
              final state = job['state'] ?? '-';
              final startDate = (job['startDate'] as Timestamp?)?.toDate();
              final endDate = (job['endDate'] as Timestamp?)?.toDate();
              final startTime = job['startTime'] ?? 'N/A';
              final endTime = job['endTime'] ?? 'N/A';
              final salary = job['salary'] ?? '0';
              final salaryType = job['salaryType'] ?? '/day';
              final status = job['status'] ?? 'active';

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                color: Colors.white,
                elevation: 3,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(jobName,
                          style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFA5B299))),
                      const SizedBox(height: 6),
                      Text('$category | $experience experience',
                          style: const TextStyle(fontSize: 14, color: Colors.grey)),
                      const SizedBox(height: 6),
                      Text('Location: $city, $state'),
                      const SizedBox(height: 6),
                      Text(
                        startDate != null && endDate != null
                            ? 'Date: ${DateFormat('dd MMM yyyy').format(startDate)} - ${DateFormat('dd MMM yyyy').format(endDate)}'
                            : 'Date: N/A',
                      ),
                      const SizedBox(height: 6),
                      Text('Time: $startTime - $endTime'),
                      const SizedBox(height: 6),
                      Text('Salary: RM $salary $salaryType',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Text('Status: ${status[0].toUpperCase()}${status.substring(1)}'),

                      const SizedBox(height: 10),
                      Center(
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFA5B299),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ManageJobPage(
                                    jobId: jobId,
                                    jobName: jobName,
                                  ),
                                ),
                              );
                            },
                            child: const Text(
                              'Manage Job',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFFA5B299),
        icon: const Icon(Icons.add),
        label: const Text('Add Job'),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddJobPage()),
          );
        },
      ),
    );
  }
}
