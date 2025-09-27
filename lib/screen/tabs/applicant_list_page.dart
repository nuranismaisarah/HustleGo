import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'applicant_profile_page.dart';
import '../chat_screen.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';


class ApplicantListPage extends StatefulWidget {
  final String jobId;

  const ApplicantListPage({super.key, required this.jobId});

  @override
  State<ApplicantListPage> createState() => _ApplicantListPageState();
}

class _ApplicantListPageState extends State<ApplicantListPage> {
  final openAiApiKey = dotenv.env['API_KEY'];


  List<Map<String, dynamic>> applicants = [];
  bool isLoading = true;
  bool aiSorted = false;

  @override
  void initState() {
    super.initState();
    fetchApplicants();
  }

  Future<void> fetchApplicants() async {
    final currentUserId = FirebaseAuth.instance.currentUser!.uid;

    try {
      final jobDoc = await FirebaseFirestore.instance
          .collection('jobs')
          .doc(widget.jobId)
          .get();

      if (!jobDoc.exists) {
        print("❌ Job not found");
        setState(() => isLoading = false);
        return;
      }

      final jobData = jobDoc.data()!;
      final jobOwnerId = jobData['userId'];

      //only owner can see applicants
      if (jobOwnerId != currentUserId) {
        print("⚠️ Current user is not the owner of this job");
        setState(() => isLoading = false);
        return;
      }

      final applicationsSnapshot = await FirebaseFirestore.instance
          .collection('applications')
          .where('jobId', isEqualTo: widget.jobId)
          .get();

      List<Map<String, dynamic>> temp = [];

      for (var doc in applicationsSnapshot.docs) {
        final application = doc.data();
        final userId = application['userId'];

        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .get();
        final userData = userDoc.data();

        final feedbackSnapshot = await FirebaseFirestore.instance
            .collection('feedbacks')
            .where('toUserId', isEqualTo: userId)
            .get();

        double totalRating = 0;
        List<String> comments = [];
        for (var fb in feedbackSnapshot.docs) {
          totalRating += (fb['rating'] as num).toDouble();
          final comment = fb['comment'];
          if (comment != null && comment.toString().trim().isNotEmpty) {
            comments.add(comment.toString().trim());
          }
        }

        final averageRating = feedbackSnapshot.docs.isNotEmpty
            ? totalRating / feedbackSnapshot.docs.length
            : 0;

        //simpan data applicant
        temp.add({
          'applicationId': doc.id,
          'userId': userId,
          'name': userData?['fullName'] ?? 'Unknown',
          'email': userData?['email'] ?? 'No email',
          'skills': userData?['skills'] ?? 'No skills listed',
          'experience': userData?['experience'] ?? 'No experience',
          'status': application['status'] ?? 'pending',
          'rating': averageRating.toStringAsFixed(1),
          'feedbacks':
          comments.isNotEmpty ? comments.join('; ') : 'No feedbacks',
          'profileImage': userData?['profileImage'],
        });
      }

      setState(() {
        applicants = temp;
        isLoading = false;
      });
    } catch (e) {
      print("❌ Error fetching applicants: $e");
      setState(() => isLoading = false);
    }
  }

  //AI to rank applicants based on skills, experience, rating
  Future<void> runAiRanking() async {
    if (applicants.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No applicants to rank.')),
      );
      return;
    }

    int maxSelectable = applicants.length;
    int selectedTopN = 1;
    bool? justRank = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(builder: (context, setState) {
          return AlertDialog(
            title: const Text("AI Recommendation"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("Do you want AI to auto-select top applicants?"),
                const SizedBox(height: 12),
                DropdownButton<int>(
                  value: selectedTopN,
                  items: List.generate(maxSelectable, (index) => index + 1)
                      .map((n) => DropdownMenuItem(
                    value: n,
                    child: Text(n.toString()),
                  ))
                      .toList(),
                  onChanged: (val) {
                    setState(() {
                      selectedTopN = val ?? 1;
                    });
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Just Rank"),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context, true); // Auto-select
                },
                child: const Text("Auto-select"),
              ),
            ],
          );
        });
      },
    );

    setState(() => isLoading = true);

    final jobDoc = await FirebaseFirestore.instance
        .collection('jobs')
        .doc(widget.jobId)
        .get();
    final jobData = jobDoc.data()!;
    final jobTitle = jobData['jobName'] ?? 'Unknown';
    final jobSkills = jobData['skills'] ?? 'No skills listed';


    //call openAI
    final response = await http.post(
      Uri.parse('https://api.openai.com/v1/chat/completions'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $openAiApiKey',
      },
      body: jsonEncode({
        "model": "gpt-4",
        "messages": [
          {
            "role": "system",
            "content":
            "You are a helpful job assistant. For each applicant, give a score from 0–100 and a short 1–2 sentence summary. Include their SKILLS, EXPERIENCE, RATING, and feedback. Return ONLY JSON like:\n[\n  {\"name\": \"Ali\", \"score\": 90, \"reason\": \"...\"},\n  ...\n]"
          },
          {
            "role": "user",
            "content": '''
Job: $jobTitle
Required Skills: $jobSkills

Applicants:
${applicants.map((a) => '''
Name: ${a['name']}
Skills: ${a['skills']}
Experience: ${a['experience']}
Rating: ${a['rating']}
Feedbacks: ${a['feedbacks']}
''').join('\n')}
'''
          }
        ],
        "temperature": 0.6,
      }),
    );

    if (response.statusCode == 200) {
      final body = jsonDecode(response.body);
      final content = body['choices'][0]['message']['content'];

      final jsonStart = content.indexOf('[');
      final jsonEnd = content.lastIndexOf(']');
      final jsonString = content.substring(jsonStart, jsonEnd + 1);

      try {
        final parsed = jsonDecode(jsonString);

        if (parsed is List) {
          for (var item in parsed) {
            for (var applicant in applicants) {
              String aiName = item['name'].toString().toLowerCase().trim();
              String localName =
              applicant['name'].toString().toLowerCase().trim();
              if (localName.contains(aiName) || aiName.contains(localName)) {
                applicant['score'] = item['score'];
                applicant['reason'] = item['reason'];
              }
            }
          }

          applicants.sort((a, b) =>
              (b['score'] ?? 0).compareTo(a['score'] ?? 0));

          if (justRank == true) {
            for (int i = 0; i < applicants.length; i++) {
              String status = (i < selectedTopN) ? 'approved' : 'rejected';
              updateApplicationStatus(applicants[i]['applicationId'], status);
            }
          }

          setState(() {
            aiSorted = true;
            isLoading = false;
          });
        }
      } catch (e) {
        print("⚠️ Error parsing AI response: $e");
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('AI result error.')),
        );
        setState(() => isLoading = false);
      }
    } else {
      print("❌ OpenAI error: ${response.body}");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("AI failed: ${response.body}")),
      );
      setState(() => isLoading = false);
    }
  }

  Future<void> updateApplicationStatus(
      String applicationId, String status) async {

    // Update local state dulu biar UI laju
    setState(() {
      for (var a in applicants) {
        if (a['applicationId'] == applicationId) {
          a['status'] = status;
          break;
        }
      }
    });

    final ref =
    FirebaseFirestore.instance.collection('applications').doc(applicationId);
    final snapshot = await ref.get();
    if (!snapshot.exists) return;

    final data = snapshot.data()!;
    final userId = data['userId'];
    final jobId = data['jobId'];

    // Ambil job name untuk notification
    final jobSnapshot =
    await FirebaseFirestore.instance.collection('jobs').doc(jobId).get();
    final jobTitle = jobSnapshot.data()?['jobName'] ?? 'a job';

    if (status == 'approved') {
      await ref.update({
        'status': 'approved',
        'paymentStatus': 'unpaid',
        'approvedAt': Timestamp.now(),
      });

      // Payment tetap sama, jangan ubah
      await FirebaseFirestore.instance.collection('payments').add({
        'applicationId': applicationId,
        'jobId': jobId,
        'userId': userId,
        'amount': 0,
        'paymentStatus': 'unpaid',
        'createdAt': Timestamp.now(),
      });

      await FirebaseFirestore.instance.collection('notifications').add({
        'userId': userId,
        'jobId': jobId,
        'applicationId': applicationId,
        'type': 'application_status',
        'status': 'approved',
        'message': 'Your application for "$jobTitle" was APPROVED.',
        'timestamp': Timestamp.now(),
        'seen': false,
      });

    } else {
      await ref.update({'status': 'rejected'});

      // Notification update supaya pasti keluar
      await FirebaseFirestore.instance.collection('notifications').add({
        'userId': userId, // freelancer id
        'jobId': jobId,
        'applicationId': applicationId,
        'type': 'application_status',
        'status': 'rejected',
        'message': 'Your application for "$jobTitle" was REJECTED',
        'timestamp': Timestamp.now(),
        'seen': false,
      });
    }}



  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    //pisahkan ikut status
    final rejectedApplicants =
    applicants.where((a) => a['status'] == 'rejected').toList();
    final otherApplicants =
    applicants.where((a) => a['status'] != 'rejected').toList();

    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        title: const Text('Applicants'),
        backgroundColor: const Color(0xFFA5B299),
        actions: [
          TextButton.icon(
            onPressed: runAiRanking,
            icon: const Icon(Icons.auto_fix_high, color: Colors.white),
            label: const Text("AI Recommend",
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : applicants.isEmpty
          ? const Center(child: Text('No applicants found.'))
          : ListView(
        children: [
          /// Non-rejected applicants
          ...otherApplicants
              .map((a) => applicantCard(context, a, currentUserId))
              .toList(),

          /// Rejected applicants (default collapsed)
          if (rejectedApplicants.isNotEmpty)
            ExpansionTile(
              initiallyExpanded: false,
              title: const Text(
                "Rejected Applicants",
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.red),
              ),
              children: rejectedApplicants
                  .map((a) => applicantCard(context, a, currentUserId))
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget applicantCard(
      BuildContext context, Map<String, dynamic> a, String? currentUserId) {
    final index = applicants.indexOf(a);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.grey[300],
              backgroundImage: a['profileImage'] != null
                  ? NetworkImage(a['profileImage'])
                  : null,
              child: a['profileImage'] == null
                  ? const Icon(Icons.person, color: Colors.black54)
                  : null,
            ),
            title: Text(a['name']),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a['email']),
                if (aiSorted && index == 0)
                  const Text("⭐ AI Recommended",
                      style: TextStyle(color: Colors.green)),
              ],
            ),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ApplicantProfilePage(userId: a['userId']),
                ),
              );
            },
          ),
          Padding(
            padding:
            const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Status: ${a['status'].toString().toUpperCase()}',
                  style: TextStyle(
                    color: a['status'] == 'approved'
                        ? Colors.green
                        : a['status'] == 'rejected'
                        ? Colors.red
                        : Colors.orange,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton(
                      onPressed: a['status'] == 'pending'
                          ? () => updateApplicationStatus(
                          a['applicationId'], 'approved')
                          : null,
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green),
                      child: const Text('Approve'),
                    ),
                    ElevatedButton(
                      onPressed: a['status'] == 'pending'
                          ? () => updateApplicationStatus(
                          a['applicationId'], 'rejected')
                          : null,
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red),
                      child: const Text('Reject'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        final sortedIds = [currentUserId!, a['userId']]..sort();
                        final chatId = sortedIds.join('_');
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(
                              chatId: chatId,
                              otherUserName: a['name'],
                              receiverId: a['userId'],
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueGrey),
                      child: const Text('Chat'),
                    ),
                  ],
                ),
                if (aiSorted && a['score'] != null)
                  ExpansionTile(
                    title: const Text("AI Summary"),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        child: Text(a['reason'] ?? 'No reason provided'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
