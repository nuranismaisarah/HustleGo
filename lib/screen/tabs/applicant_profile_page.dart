import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class ApplicantProfilePage extends StatefulWidget {
  final String userId;

  const ApplicantProfilePage({super.key, required this.userId});

  @override
  State<ApplicantProfilePage> createState() => _ApplicantProfilePageState();
}

class _ApplicantProfilePageState extends State<ApplicantProfilePage> with TickerProviderStateMixin {
  Map<String, dynamic>? userData;
  late TabController _tabController;
  bool isExpanded = false;
  double? averageRating;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    fetchProfile(widget.userId);
    calculateAverageRating();
  }

  Future<void> fetchProfile(String userId) async {
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(userId).get();
      if (doc.exists) {
        setState(() {
          userData = doc.data();
        });
      }
    } catch (e) {
      print('Error fetching user data: $e');
    }
  }

  Future<void> calculateAverageRating() async {
    final feedbackSnapshot = await FirebaseFirestore.instance
        .collection('feedbacks')
        .where('toUserId', isEqualTo: widget.userId)
        .get();

    if (feedbackSnapshot.docs.isNotEmpty) {
      final ratings = feedbackSnapshot.docs
          .map((doc) => (doc['rating'] as num).toDouble())
          .toList();

      final total = ratings.reduce((a, b) => a + b);
      setState(() {
        averageRating = total / ratings.length;
      });
    } else {
      setState(() {
        averageRating = 0;
      });
    }
  }

  String displayText(String? value) {
    return (value == null || value.trim().isEmpty) ? 'N/A' : value;
  }

  String? formatField(dynamic value) {
    if (value == null) return null;
    if (value is List) return value.join(', ');
    return value.toString();
  }

  TextStyle displayTextStyle(String? value) {
    return value == null || value.trim().isEmpty
        ? const TextStyle(fontSize: 15, fontStyle: FontStyle.italic, color: Colors.grey)
        : const TextStyle(fontSize: 15);
  }

  Widget buildStarRating(double rating) {
    List<Widget> stars = [];
    for (int i = 1; i <= 5; i++) {
      if (i <= rating.floor()) {
        stars.add(const Icon(Icons.star, color: Colors.amber, size: 20));
      } else if (i - rating <= 0.5) {
        stars.add(const Icon(Icons.star_half, color: Colors.amber, size: 20));
      } else {
        stars.add(const Icon(Icons.star_border, color: Colors.amber, size: 20));
      }
    }
    return Row(children: stars);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        title: const Text('Applicant Profile'),
        backgroundColor: const Color(0xFFA5B299),
      ),
      body: userData == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Container(
            color: const Color(0xFF8F9984),
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 50,
                      backgroundColor: Colors.grey[300],
                      backgroundImage: userData!['profileImage'] != null
                          ? NetworkImage(userData!['profileImage'])
                          : null,
                      child: userData!['profileImage'] == null
                          ? const Icon(Icons.person, size: 60)
                          : null,
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayText(userData!['fullName']),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          averageRating == null
                              ? const CircularProgressIndicator(color: Colors.white)
                              : Row(
                            children: [
                              buildStarRating(averageRating!),
                              const SizedBox(width: 8),
                              Text(
                                '(${averageRating!.toStringAsFixed(1)})',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ExpansionTile(
                    initiallyExpanded: false,
                    title: const Text("User Info", style: TextStyle(fontWeight: FontWeight.bold)),
                    onExpansionChanged: (bool expanded) {
                      setState(() {
                        isExpanded = expanded;
                      });
                    },
                    children: [
                      SizedBox(
                        height: 240,
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              _infoTile(Icons.email, 'Email', userData!['email']),
                              _infoTile(Icons.cake, 'Date of Birth', userData!['dateOfBirth']),
                              _infoTile(Icons.male, 'Gender', userData!['gender']),
                              _infoTile(Icons.phone, 'Phone', userData!['phone']),
                              _infoTile(Icons.home, 'Address', userData!['addressUnit']),
                              _infoTile(Icons.star, 'Skills', formatField(userData!['skills'])),
                              _infoTile(Icons.work, 'Experience', formatField(userData!['experience'])),
                              _infoTile(Icons.language, 'Languages', formatField(userData!['languages'])),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            color: const Color(0xFF8F9984),
            child: TabBar(
              controller: _tabController,
              labelColor: Colors.black,
              unselectedLabelColor: Colors.black54,
              indicatorColor: Colors.white,
              tabs: const [
                Tab(text: 'Posts'),
                Tab(text: 'Feedback'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _postsTab(),
                _feedbackTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoTile(IconData icon, String title, String? value) {
    return ListTile(
      leading: Icon(icon, color: Colors.blueAccent),
      title: Text(title),
      subtitle: Text(displayText(value), style: displayTextStyle(value)),
    );
  }

  // POSTS TAB
  Widget _postsTab() {
    final postsRef = FirebaseFirestore.instance
        .collection('posts')
        .where('userId', isEqualTo: widget.userId)
        .orderBy('timestamp', descending: true);

    return StreamBuilder<QuerySnapshot>(
      stream: postsRef.snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final posts = snapshot.data!.docs;
        if (posts.isEmpty) {
          return const Center(child: Text('No posts found.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: posts.length,
          itemBuilder: (context, index) {
            final postDoc = posts[index];
            final post = postDoc.data() as Map<String, dynamic>;
            final likes = List<String>.from(post['likes'] ?? []);
            final currentUserId = FirebaseAuth.instance.currentUser?.uid;
            final isLiked = currentUserId != null && likes.contains(currentUserId);

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header: profile image + name + timestamp
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundImage: userData?['profileImage'] != null
                              ? NetworkImage(userData!['profileImage'])
                              : null,
                          child: userData?['profileImage'] == null
                              ? const Icon(Icons.person)
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              userData?['fullName'] ?? 'Unknown User',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            if (post['timestamp'] != null)
                              Text(
                                DateFormat('dd MMM yyyy, hh:mm a')
                                    .format((post['timestamp'] as Timestamp).toDate()),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Post content
                    if (post['content'] != null && post['content'].toString().isNotEmpty)
                      Text(post['content'], style: const TextStyle(fontSize: 15)),

                    // Post image
                    if (post['imageUrl'] != null && post['imageUrl'].toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(post['imageUrl']),
                        ),
                      ),

                    const SizedBox(height: 10),

                    // Like button + count
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            isLiked ? Icons.favorite : Icons.favorite_border,
                            color: isLiked ? Colors.red : Colors.grey,
                          ),
                          onPressed: () async {
                            if (currentUserId == null) return;
                            final postRef = FirebaseFirestore.instance
                                .collection('posts')
                                .doc(postDoc.id);
                            if (isLiked) {
                              await postRef.update({
                                'likes': FieldValue.arrayRemove([currentUserId])
                              });
                            } else {
                              await postRef.update({
                                'likes': FieldValue.arrayUnion([currentUserId])
                              });
                            }
                          },
                        ),
                        Text("${likes.length} likes"),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // FEEDBACK TAB
  Widget _feedbackTab() {
    final feedbackRef = FirebaseFirestore.instance
        .collection('feedbacks')
        .where('toUserId', isEqualTo: widget.userId);

    return StreamBuilder<QuerySnapshot>(
      stream: feedbackRef.snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final feedbacks = snapshot.data!.docs
          ..sort((a, b) {
            final aTime = (a['timestamp'] as Timestamp?)?.toDate() ?? DateTime(2000);
            final bTime = (b['timestamp'] as Timestamp?)?.toDate() ?? DateTime(2000);
            return bTime.compareTo(aTime);
          });

        if (feedbacks.isEmpty) {
          return const Center(child: Text('No feedback found.'));
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: feedbacks.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final int rating = data['rating'] ?? 0;
            final String comment = data['comment'] ?? '';
            final Timestamp timestamp = data['timestamp'] ?? Timestamp.now();
            final DateTime date = timestamp.toDate();
            final String? jobTitle = data['jobTitle'];
            final String? jobId = data['jobId'];

            if (jobTitle != null) {
              return _buildFeedbackCard(jobTitle, rating, comment, date);
            } else if (jobId != null) {
              return FutureBuilder<DocumentSnapshot>(
                future: FirebaseFirestore.instance.collection('jobs').doc(jobId).get(),
                builder: (context, jobSnapshot) {
                  String fallbackTitle = 'Unknown Job';
                  if (jobSnapshot.hasData && jobSnapshot.data!.exists) {
                    final jobData = jobSnapshot.data!.data() as Map<String, dynamic>;
                    fallbackTitle = jobData['jobName'] ?? fallbackTitle;
                  }

                  return _buildFeedbackCard(fallbackTitle, rating, comment, date);
                },
              );
            } else {
              return _buildFeedbackCard('Unknown Job', rating, comment, date);
            }
          }).toList(),
        );
      },
    );
  }

  Widget _buildFeedbackCard(String jobTitle, int rating, String comment, DateTime date) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Job: $jobTitle',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: List.generate(5, (index) {
              return Icon(
                index < rating ? Icons.star : Icons.star_border,
                color: Colors.amber,
                size: 18,
              );
            }),
          ),
          const SizedBox(height: 6),
          Text(
            comment,
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.bottomRight,
            child: Text(
              'Date: ${date.day}/${date.month}/${date.year}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }
}
