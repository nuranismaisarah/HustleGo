import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../profile/edit_profile_job_creator_screen.dart';
import 'new_post_page.dart';

class ProfileCreatorTab extends StatefulWidget {
  const ProfileCreatorTab({super.key});

  @override
  State<ProfileCreatorTab> createState() => _ProfileCreatorTabState();
}

class _ProfileCreatorTabState extends State<ProfileCreatorTab>
    with TickerProviderStateMixin {
  User? currentUser;
  Map<String, dynamic>? userData;
  late TabController _tabController;
  bool isExpanded = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentUserAndProfile();
    _tabController = TabController(length: 2, vsync: this); // Created & Posts
  }

  Future<void> _loadCurrentUserAndProfile() async {
    currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .get();
      if (doc.exists) {
        setState(() {
          userData = doc.data();
        });
      }
    }
  }

  String displayText(String? value) {
    return value == null || value
        .trim()
        .isEmpty ? 'Please fill in...' : value;
  }

  TextStyle displayTextStyle(String? value) {
    return value == null || value
        .trim()
        .isEmpty
        ? const TextStyle(
      fontSize: 15,
      fontStyle: FontStyle.italic,
      color: Colors.grey,
    )
        : const TextStyle(fontSize: 15);
  }

  String? formatField(dynamic value) {
    if (value == null) return null;
    if (value is List) return value.join(', ');
    return value.toString();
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
            Text(
              'My Profile',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.black),
            ),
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
                                displayText(userData!['companyName']),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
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
                                            EditProfileJobCreatorScreen(
                                                userId: currentUser!.uid),
                                      ),
                                    );
                                    setState(() {});
                                    await _loadCurrentUserAndProfile();
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius:
                                      BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.all(6),
                                  ),
                                  child: const Text(
                                    "Edit Profile",
                                    style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 14),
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
                        "Company Info",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onExpansionChanged: (bool expanded) {
                        setState(() {
                          isExpanded = expanded;
                        });
                      },
                      children: [
                        SizedBox(
                          height: 200,
                          child: SingleChildScrollView(
                            child: Column(
                              children: [
                                _infoTile(Icons.business, 'Company Name',
                                    userData!['companyName']),
                                _infoTile(Icons.email, 'Email',
                                    currentUser?.email),
                                _infoTile(Icons.phone, 'Phone',
                                    userData!['phone']),
                                _infoTile(Icons.location_city, 'Address',
                                    userData!['address']),
                                _infoTile(Icons.info, 'About Company',
                                    userData!['aboutCompany']),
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
                  Tab(text: 'Created'),
                  Tab(text: 'Posts'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _createdTab(),
                  _postTab(),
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

  Widget _createdTab() {
    final jobsRef = FirebaseFirestore.instance
        .collection('jobs')
        .where('userId', isEqualTo: currentUser!.uid);

    return StreamBuilder<QuerySnapshot>(
      stream: jobsRef.snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final jobs = snapshot.data!.docs;
        if (jobs.isEmpty) {
          return const Center(child: Text('No created jobs found.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: jobs.length,
          itemBuilder: (context, index) {
            final job = jobs[index].data() as Map<String, dynamic>;
            return Card(
              child: ListTile(
                title: Text(job['jobName'] ?? 'Untitled'),
                subtitle: Text(job['city'] ?? ''),
              ),
            );
          },
        );
      },
    );
  }

  Widget _postTab() {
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
                                      userData?['companyName'] ?? 'Unknown User',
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

}