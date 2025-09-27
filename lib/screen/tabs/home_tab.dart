import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../job_details_page.dart';
import 'chatbot_screen.dart'; // make sure this path is correct

class HomeTab extends StatelessWidget {
  final VoidCallback onExplorePressed;
  final Color buttonColor;

  const HomeTab({
    Key? key,
    required this.onExplorePressed,
    required this.buttonColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF8f9984),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    '✨ Welcome to HustleGo ✨',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Your all-in-one freelancing platform.\n'
                        'Whether you\'re looking to hire skilled freelancers or find your next gig, HustleGo connects talent with opportunity — fast, easy, and secure.\n\n'
                        'Create jobs. Apply for jobs. Grow your hustle.\n'
                        'SMART WORK STARTS HERE.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Features',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 270,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _buildFeatureCard(
                    'assets/job_launcher.png',
                    '💼 Job Launcher',
                    'Post jobs and attract top freelance talent.',
                  ),
                  _buildFeatureCard(
                    'assets/smart_apply.png',
                    '📝 Smart Apply',
                    'Match your skills. Get noticed and hired.',
                  ),
                  _buildFeatureCard(
                    'assets/instant_connect.png',
                    '💬 Instant Connect',
                    'Chat in real-time and build relationships.',
                  ),
                  _buildFeatureCard(
                    'assets/trust_feedback.png',
                    '🌟 Trust & Feedback',
                    'Rate, review, and build your reputation.',
                  ),
                  _buildFeatureCard(
                    'assets/ai_chat.png',
                    '🤖 AI Chatbot',
                    'Ask anything. Get job help using AI assistant.',
                    button: GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ChatbotScreen(),
                          ),
                        );
                      },
                      child: const Center(
                        child: Text(
                          "Try Now",
                          style: TextStyle(
                            color: Color(0xFF7A6F60),
                            decoration: TextDecoration.underline,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  _buildFeatureCard(
                    'assets/ai_recommend.png',
                    '🎯 AI Recommendation',
                    'Find suitable applicants using AI suggestions.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Newest Jobs',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('jobs')
                  .orderBy('createdAt', descending: true)
                  .limit(5)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text("Something went wrong loading jobs.");
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final jobs = snapshot.data!.docs;

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: jobs.length + 1,
                  itemBuilder: (context, index) {
                    if (index < jobs.length) {
                      final doc = jobs[index];
                      final job = doc.data() as Map<String, dynamic>;

                      final jobName = job['jobName'] ?? 'No Title';
                      final category = job['category'] ?? '-';
                      final experience = job['experience'] ?? '-';
                      final salary = job['salary'] ?? '0';
                      final salaryType = job['salaryType'] ?? '/day'; // 👈 Added
                      final city = job['city'] ?? '-';
                      final state = job['state'] ?? '-';
                      final startDate = (job['startDate'] as Timestamp?)?.toDate();
                      final endDate = (job['endDate'] as Timestamp?)?.toDate();
                      final startTime = job['startTime'] ?? 'N/A';
                      final endTime = job['endTime'] ?? 'N/A';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(15),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => JobDetailsPage(job: doc),
                              ),
                            );
                          },
                          child: Card(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                            elevation: 6,
                            shadowColor: Colors.grey.shade300,
                            color: Colors.white,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    jobName,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFA5B299),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text('$category | $experience'),
                                  const SizedBox(height: 6),
                                  Text('$city, $state'),
                                  const SizedBox(height: 6),
                                  Text(
                                    (startDate != null && endDate != null)
                                        ? '${DateFormat('dd MMM').format(startDate)} - ${DateFormat('dd MMM').format(endDate)}'
                                        : 'Date: N/A',
                                  ),
                                  const SizedBox(height: 6),
                                  Text('$startTime - $endTime'),
                                  const SizedBox(height: 6),
                                  Text(
                                    'RM $salary $salaryType', // 👈 UPDATED
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    } else {
                      return Center(
                        child: ElevatedButton.icon(
                          onPressed: onExplorePressed,
                          icon: const Icon(Icons.explore),
                          label: const Text("Explore More"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: buttonColor,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      );
                    }
                  },
                );
              },
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureCard(
      String imagePath,
      String title,
      String description, {
        Widget? button,
      }) {
    return Container(
      width: 250,
      margin: const EdgeInsets.only(right: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade300,
            blurRadius: 6,
            offset: const Offset(2, 2),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
            child: Image.asset(
              imagePath,
              height: 120,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFA5B299),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: const TextStyle(fontSize: 13),
                ),
                if (button != null) ...[
                  const SizedBox(height: 10),
                  button,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
