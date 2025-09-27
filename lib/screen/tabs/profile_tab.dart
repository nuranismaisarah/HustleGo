import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../profile/edit_profile_screen.dart';
import 'salary_summary_page.dart'; // <-- NEW PAGE IMPORT
import 'new_post_page.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> with TickerProviderStateMixin {
  User? currentUser;
  Map<String, dynamic>? userData;
  late TabController _tabController;
  bool isExpanded = false;
  double averageRating = 0.0;

  @override
  void initState() {
    super.initState();
    _loadCurrentUserAndProfile();
    _tabController = TabController(length: 2, vsync: this); // ✅ 2 Tab (Posts + Feedback)
  }

  Future<void> _loadCurrentUserAndProfile() async {
    currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      await fetchProfile(currentUser!.uid);
      await fetchAverageRating(currentUser!.uid);
    }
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
      print('Error fetching profile: $e');
    }
  }

  Future<void> fetchAverageRating(String userId) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('feedbacks')
          .where('toUserId', isEqualTo: userId)
          .get();

      double total = 0;
      int count = 0;

      for (var doc in snapshot.docs) {
        final data = doc.data();
        if (data.containsKey('rating')) {
          total += (data['rating'] ?? 0).toDouble();
          count++;
        }
      }

      setState(() {
        averageRating = count > 0 ? total / count : 0.0;
      });
    } catch (e) {
      print('Error calculating average rating: $e');
    }
  }

  String displayText(String? value) {
    return value == null || value.trim().isEmpty ? 'Please fill in...' : value;
  }

  TextStyle displayTextStyle(String? value) {
    return value == null || value.trim().isEmpty
        ? const TextStyle(fontSize: 15, fontStyle: FontStyle.italic, color: Colors.grey)
        : const TextStyle(fontSize: 15);
  }

  String? formatField(dynamic value) {
    if (value == null) return null;
    if (value is List) return value.join(', ');
    return value.toString();
  }

  Widget _buildStarRating(double rating) {
    int fullStars = rating.floor();
    return Row(
      children: [
        ...List.generate(5, (index) {
          if (index < fullStars) {
            return const Icon(Icons.star, color: Colors.yellow, size: 20);
          } else {
            return const Icon(Icons.star_border, color: Colors.white, size: 20);
          }
        }),
        const SizedBox(width: 8),
        Text(
          '(${rating.toStringAsFixed(1)})',
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF8F9984),
        elevation: 0,
        title: const Row(
          children: [
            Icon(Icons.person, color: Colors.black),
            SizedBox(width: 10),
            Text('My Profile', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
          ],
        ),
      ),
      body: currentUser == null || userData == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
        child: Column(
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
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                displayText(userData!['fullName']),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _buildStarRating(averageRating),
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: SizedBox(
                                width: 130,
                                height: 35,
                                child: ElevatedButton(
                                  onPressed: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            EditProfileScreen(userId: currentUser!.uid),
                                      ),
                                    );
                                    setState(() {}); // Trigger rebuild
                                    await fetchProfile(currentUser!.uid);
                                    await fetchAverageRating(currentUser!.uid);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.all(6),
                                  ),
                                  child: const Text(
                                    "Edit Profile",
                                    style: TextStyle(color: Colors.black, fontSize: 14),
                                  ),
                                ),
                              ),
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
                      title: const Text(
                        "User Info",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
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
                                _infoTile(Icons.email, 'Email', currentUser?.email),
                                _infoTile(Icons.cake, 'Date of Birth', userData!['dateOfBirth']),
                                _infoTile(Icons.person_2, 'Gender', userData!['gender']),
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
                  const SizedBox(height: 10),
                  // ✅ NEW SALARY SUMMARY BUTTON
                  ListTile(
                    leading: const Icon(Icons.account_balance_wallet, color: Colors.black),
                    title: const Text('Salary Summary'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    tileColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SalarySummaryPage()),
                      );
                    },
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
                  Tab(text: 'Posts'),    // ✅ Kiri
                  Tab(text: 'Feedback'), // ✅ Kanan
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _postsTab(),    // ✅ Posts tab
                  _feedbackTab(), // ✅ Feedback tab
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoTile(IconData icon, String title, String? value) {
    return ListTile(
      leading: Icon(icon, color: Colors.blueAccent),
      title: Text(title),
      subtitle: Text(
        displayText(value),
        style: displayTextStyle(value),
      ),
    );
  }

  Widget _postsTab() {
    final postsRef = FirebaseFirestore.instance
        .collection('posts')
        .where('userId', isEqualTo: currentUser!.uid) // 👉 kalau kau nak semua user post, buang where ni
        .orderBy('timestamp', descending: true);

    return Stack(
      children: [
        StreamBuilder<QuerySnapshot>(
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
                final postId = postDoc.id;

                // Likes list
                final likes = List<String>.from(post['likes'] ?? []);
                final isLiked = likes.contains(currentUser!.uid);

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
                        // header: profile + menu
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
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
                                            .format(
                                            (post['timestamp'] as Timestamp).toDate()),
                                        style: const TextStyle(
                                            fontSize: 12, color: Colors.grey),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            // Menu untuk delete
                            PopupMenuButton<String>(
                              onSelected: (value) async {
                                if (value == 'delete') {
                                  await FirebaseFirestore.instance
                                      .collection('posts')
                                      .doc(postId)
                                      .delete();
                                }
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text("Delete"),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // content
                        if (post['content'] != null &&
                            post['content'].toString().isNotEmpty)
                          Text(
                            post['content'],
                            style: const TextStyle(fontSize: 15),
                          ),

                        // image kalau ada
                        if (post['imageUrl'] != null &&
                            post['imageUrl'].toString().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.network(post['imageUrl']),
                            ),
                          ),

                        const SizedBox(height: 10),

                        // like button + count
                        Row(
                          children: [
                            IconButton(
                              icon: Icon(
                                isLiked ? Icons.favorite : Icons.favorite_border,
                                color: isLiked ? Colors.red : Colors.grey,
                              ),
                              onPressed: () async {
                                final postRef = FirebaseFirestore.instance
                                    .collection('posts')
                                    .doc(postId);
                                if (isLiked) {
                                  await postRef.update({
                                    'likes': FieldValue.arrayRemove([currentUser!.uid])
                                  });
                                } else {
                                  await postRef.update({
                                    'likes': FieldValue.arrayUnion([currentUser!.uid])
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
        ),
        Positioned(
          bottom: 20,
          right: 20,
          child: FloatingActionButton(
            backgroundColor: const Color(0xFF8F9984),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      NewPostPage(currentUserId: currentUser!.uid),
                ),
              );
            },
            child: const Icon(Icons.add, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _feedbackTab() {
    final feedbackRef = FirebaseFirestore.instance
        .collection('feedbacks')
        .where('toUserId', isEqualTo: currentUser!.uid);

    return StreamBuilder<QuerySnapshot>(
      stream: feedbackRef.snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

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

            if (jobTitle != null && jobTitle.isNotEmpty) {
              return _buildFeedbackCard(jobTitle, rating, comment, date);
            } else if (jobId != null && jobId.isNotEmpty) {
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.comment, color: Colors.blueAccent, size: 28),
          const SizedBox(width: 12),
          Expanded(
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
          ),
        ],
      ),
    );
  }
}
