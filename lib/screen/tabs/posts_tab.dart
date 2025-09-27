import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PostsTab extends StatefulWidget {
  final String userId; // ambik id user untuk fetch posts

  const PostsTab({super.key, required this.userId});

  @override
  State<PostsTab> createState() => _PostsTabState();
}

class _PostsTabState extends State<PostsTab> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('posts')
            .where('creatorId', isEqualTo: widget.userId)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text("No posts yet."),
            );
          }

          final posts = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index].data() as Map<String, dynamic>;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      /// Post Title
                      if (post['title'] != null &&
                          post['title'].toString().isNotEmpty)
                        Text(
                          post['title'],
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                      const SizedBox(height: 6),

                      /// Post Content
                      if (post['content'] != null &&
                          post['content'].toString().isNotEmpty)
                        Text(
                          post['content'],
                          style: const TextStyle(fontSize: 15),
                        ),

                      const SizedBox(height: 8),

                      /// Image (kalau ada)
                      if (post['imageUrl'] != null &&
                          post['imageUrl'].toString().isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            post['imageUrl'],
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: 200,
                            errorBuilder: (context, error, stackTrace) {
                              return const Text("Image failed to load");
                            },
                          ),
                        ),

                      const SizedBox(height: 10),

                      /// Post Date
                      Align(
                        alignment: Alignment.bottomRight,
                        child: Text(
                          post['createdAt'] != null
                              ? post['createdAt'].toDate().toString()
                              : '',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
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

      /// Floating Add Post Button
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // pergi ke page Add Post
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const AddPostPage(),
            ),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

/// contoh Add Post Page
class AddPostPage extends StatelessWidget {
  const AddPostPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Add Post")),
      body: const Center(
        child: Text("Form Add Post kat sini"),
      ),
    );
  }
}
