import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:badges/badges.dart' as badges;
import '../chat_screen.dart';
import '../notifications/notification_page.dart';

class AppliedJobsPage extends StatefulWidget {
  const AppliedJobsPage({Key? key}) : super(key: key);

  @override
  State<AppliedJobsPage> createState() => _AppliedJobsPageState();
}

class _AppliedJobsPageState extends State<AppliedJobsPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  int unseenNotifications = 0;

  String selectedFilter = 'All'; // default filter
  final List<String> filters = ['All', 'Pending', 'Approved', 'Rejected', 'Completed'];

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
    if (user == null)
      return const Scaffold(
        body: Center(child: Text('Please login to see your applied jobs.')),
      );

    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF8F9984),
        title: const Text('My Applications', style: TextStyle(color: Colors.black)),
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
      body: Column(
        children: [
          // 🔹 Filter Dropdown
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                const Text('Filter: ', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: selectedFilter,
                  items: filters.map((filter) {
                    return DropdownMenuItem(
                      value: filter,
                      child: Text(filter),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        selectedFilter = value;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('applications')
                  .where('userId', isEqualTo: user.uid)
                  .snapshots(),
              builder: (context, applicationSnapshot) {
                if (applicationSnapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (applicationSnapshot.hasError) {
                  return Center(child: Text('Error: ${applicationSnapshot.error}'));
                }

                var applications = applicationSnapshot.data?.docs ?? [];
                if (applications.isEmpty) {
                  return const Center(child: Text('No applied jobs found.'));
                }

                // 🔹 Filter by selectedFilter
                applications = applications.where((appDoc) {
                  final appData = appDoc.data() as Map<String, dynamic>;
                  final appStatus = (appData['status'] ?? 'pending').toString().toLowerCase();

                  switch (selectedFilter.toLowerCase()) {
                    case 'pending':
                      return appStatus == 'pending';
                    case 'approved':
                      return appStatus == 'approved';
                    case 'rejected':
                      return appStatus == 'rejected';
                    case 'completed':
                      return appStatus == 'completed';
                    default:
                      return true;
                  }
                }).toList();

                // 🔹 Sort by appliedAt descending (latest first)
                applications.sort((a, b) {
                  final aData = a.data() as Map<String, dynamic>;
                  final bData = b.data() as Map<String, dynamic>;
                  final aTs = aData['appliedAt'] as Timestamp? ?? Timestamp.now();
                  final bTs = bData['appliedAt'] as Timestamp? ?? Timestamp.now();
                  return bTs.compareTo(aTs);
                });

                if (applications.isEmpty) {
                  return const Center(child: Text('No applications match this filter.'));
                }

                return ListView.builder(
                  itemCount: applications.length,
                  itemBuilder: (context, index) {
                    final appData = applications[index].data() as Map<String, dynamic>;
                    final jobId = appData['jobId'];
                    final applicationStatus = appData['status'] ?? 'pending';

                    // 🔹 Determine paid based on paymentStatus
                    final paid = (appData['paymentStatus']?.toString().toLowerCase() == 'paid');

                    return FutureBuilder<DocumentSnapshot>(
                      future: FirebaseFirestore.instance.collection('jobs').doc(jobId).get(),
                      builder: (context, jobSnapshot) {
                        if (jobSnapshot.connectionState == ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (!jobSnapshot.hasData || !jobSnapshot.data!.exists) {
                          return const ListTile(title: Text('Job no longer exists.'));
                        }

                        final job = jobSnapshot.data!.data() as Map<String, dynamic>;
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
                        final jobStatus = job['status'] ?? 'active';
                        final jobOwnerId = job['userId'] ?? '';

                        // Display status for card
                        final displayStatus =
                        jobStatus == 'completed' ? 'Completed' : applicationStatus;

                        Color? statusColor;
                        Color? statusTextColor;
                        switch (displayStatus.toLowerCase()) {
                          case 'approved':
                            statusColor = Colors.green[100];
                            statusTextColor = Colors.green;
                            break;
                          case 'rejected':
                            statusColor = Colors.red[100];
                            statusTextColor = Colors.red;
                            break;
                          case 'completed':
                            statusColor = Colors.blue[100];
                            statusTextColor = Colors.blue;
                            break;
                          default:
                            statusColor = Colors.orange[100];
                            statusTextColor = Colors.orange;
                        }

                        return FutureBuilder<DocumentSnapshot>(
                          future: FirebaseFirestore.instance.collection('users').doc(jobOwnerId).get(),
                          builder: (context, creatorSnapshot) {
                            final creatorName =
                            creatorSnapshot.hasData && creatorSnapshot.data!.exists
                                ? (creatorSnapshot.data!.data() as Map<String, dynamic>)['fullName'] ?? 'User'
                                : 'User';

                            // 🔹 Only show payment if approved or completed
                            Widget paymentWidget = const SizedBox.shrink();
                            if (displayStatus.toLowerCase() == 'approved' ||
                                displayStatus.toLowerCase() == 'completed') {
                              paymentWidget = Padding(
                                padding: const EdgeInsets.only(top: 6.0),
                                child: Text(
                                  'Payment: ${paid ? 'Paid' : 'Unpaid'}',
                                  style: const TextStyle(
                                      fontSize: 14, fontWeight: FontWeight.w500),
                                ),
                              );
                            }

                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              child: Card(
                                margin: EdgeInsets.zero,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                color: Colors.white,
                                elevation: 3,
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              jobName,
                                              style: const TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFFA5B299),
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: statusColor,
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              displayStatus[0].toUpperCase() + displayStatus.substring(1),
                                              style: TextStyle(
                                                color: statusTextColor,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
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
                                      paymentWidget,
                                      const SizedBox(height: 8),
                                      Center(
                                        child: Container(
                                          margin: const EdgeInsets.only(top: 10),
                                          width: MediaQuery.of(context).size.width * 0.8,
                                          child: ElevatedButton.icon(
                                            onPressed: () {
                                              final sortedIds = [user.uid, jobOwnerId]..sort();
                                              final chatId = sortedIds.join('_');

                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => ChatScreen(
                                                    chatId: chatId,
                                                    otherUserName: creatorName,
                                                    receiverId: jobOwnerId,
                                                  ),
                                                ),
                                              );
                                            },
                                            icon: const Icon(Icons.chat, size: 20),
                                            label: const Text('Chat with Job Creator'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.blueGrey,
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(vertical: 14),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(30),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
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
