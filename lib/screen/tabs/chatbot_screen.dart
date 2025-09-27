import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../job_details_page.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';


class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, String>> _messages = [];
  List<DocumentSnapshot> _jobResults = [];
  bool _loading = false;


  //function to send user's message -> process -> get answer
  Future<void> sendMessage(String userInput) async {
    setState(() {
      _messages.add({"role": "user", "content": userInput});
      _loading = true;
      _jobResults.clear();
    });

    final greetings = ['hi', 'hello', 'hey'];
    if (greetings.contains(userInput.toLowerCase())) {
      await Future.delayed(const Duration(milliseconds: 600));
      setState(() {
        _messages.add({
          "role": "assistant",
          "content": "Hi there! 😊 How can I help you find a job today?"
        });
        _loading = false;
      });
      return;
    }

    //call openAI api
    final url = Uri.parse('https://api.openai.com/v1/chat/completions');
    final headers = {
      'Authorization': 'Bearer ${dotenv.env['API_KEY']}',
      'Content-Type': 'application/json',
    };

    //body that send to openAI, the context + message
    final body = jsonEncode({
      "model": "gpt-4",
      "messages": [
        {
          "role": "system",
          "content": """
You are an AI job assistant for a freelancing platform. You help users find jobs from your internal job database.

Step 1:
Always respond in a friendly, confident, and helpful tone. If the user says things like “I love kids” or “I bake cakes,” suggest roles like babysitter or baker and say you’ll find matching jobs.

Step 2:
If possible, return a JSON like this:
{
  "category": "Others",
  "jobName": "Babysitter"
}

NEVER include city, state, or dates in the JSON unless the user specifically says them. Do not guess them. Avoid using placeholder locations like Melaka or Setapak.

You CAN use traits and interests to infer job types:
- “I love kids” → Babysitter (Others)
- “I like baking” → Baker (Cooking)

NEVER say “I don’t have real-time job access.” Always act like you can show jobs.
Only output JSON if you detect a match. Otherwise, respond normally.
"""
        },
        ..._messages.map((m) => {"role": m["role"], "content": m["content"]}),
      ],
      "temperature": 0.7,
    });

    try {
      final response = await http.post(url, headers: headers, body: body);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final reply = data['choices'][0]['message']['content'];

        try {
          // Try decoding JSON directly first
          final filters = jsonDecode(reply.trim());
          _messages.add({
            "role": "assistant",
            "content": "Awesome! I found something based on your request. Give me a moment... 🔎"
          });
          await fetchFilteredJobs(filters);
        } catch (_) {
          // Try to extract JSON part using RegExp
          final jsonMatch = RegExp(r'\{[\s\S]*?\}').firstMatch(reply);
          if (jsonMatch != null) {
            try {
              final extractedJson = jsonDecode(jsonMatch.group(0)!);
              _messages.add({
                "role": "assistant",
                "content": "Got it! Let me fetch matching jobs for you... 🔍"
              });
              await fetchFilteredJobs(extractedJson);
            } catch (_) {
              _messages.add({
                "role": "assistant",
                "content": "Sorry, I couldn't process the details. Try again?"
              });
            }
          } else {
            // If no JSON detected, show reply only if it's pure text
            if (!reply.trim().startsWith("{") &&
                !reply.trim().contains('"category"')) {
              _messages.add({"role": "assistant", "content": reply});
            } else {
              _messages.add({
                "role": "assistant",
                "content": "Okay! Let me look for suitable jobs now... 🔍"
              });
            }
          }

        Map<String, dynamic> fallbackFilters = {};
          final lc = userInput.toLowerCase();

          Map<String, List<String>> categoryKeywords = {
            'Cooking': ['cook', 'cooking', 'masak', 'chef', 'bake', 'baker', 'dessert', 'cake'],
            'Education': ['education', 'teacher', 'guru', 'tuition'],
            'Event': ['event', 'events', 'majlis', 'ceremony'],
            'Sales': ['sales', 'jualan', 'promoter', 'jual'],
            'Cleaning': ['clean', 'cleaning', 'kemas', 'housekeeping', 'cuci'],
            'Design': ['design', 'graphic', 'designer'],
            'IT': ['it', 'tech', 'developer', 'programming', 'software'],
            'Others': ['freelance', 'other', 'lain', 'random', 'babysit', 'kids', 'baby', 'childcare'],
          };

          //search category with keyword
          for (final entry in categoryKeywords.entries) {
            for (final keyword in entry.value) {
              if (lc.contains(keyword)) {
                fallbackFilters['category'] = entry.key;
                break;
              }
            }
            if (fallbackFilters.containsKey('category')) break;
          }

          if (lc.contains("melaka")) fallbackFilters['state'] = 'Melaka';
          if (lc.contains("kl") || lc.contains("kuala lumpur")) fallbackFilters['state'] = 'Kuala Lumpur';
          if (lc.contains("jasin")) fallbackFilters['city'] = 'Jasin';

          DateTime now = DateTime.now();
          DateTime todayStart = DateTime(now.year, now.month, now.day);
          DateTime todayEnd = todayStart.add(const Duration(days: 1)).subtract(const Duration(seconds: 1));

// Today
          if (lc.contains("today") || lc.contains("hari ini")) {
            fallbackFilters['startDate'] = todayStart.toIso8601String();
            fallbackFilters['endDate'] = todayEnd.toIso8601String();
          }

// Tomorrow
          else if (lc.contains("tomorrow") || lc.contains("esok")) {
            final tomorrow = todayStart.add(const Duration(days: 1));
            fallbackFilters['startDate'] = tomorrow.toIso8601String();
            fallbackFilters['endDate'] = tomorrow.add(const Duration(days: 1)).subtract(const Duration(seconds: 1)).toIso8601String();
          }

// This weekend
          else if (lc.contains("weekend")) {
            int daysUntilSaturday = (6 - now.weekday) % 7;
            DateTime sat = todayStart.add(Duration(days: daysUntilSaturday));
            DateTime sun = sat.add(const Duration(days: 1));
            fallbackFilters['startDate'] = sat.toIso8601String();
            fallbackFilters['endDate'] = sun.add(const Duration(days: 1)).subtract(const Duration(seconds: 1)).toIso8601String();
          }

// This week
          else if (lc.contains("this week") || lc.contains("minggu ini")) {
            DateTime weekStart = todayStart.subtract(Duration(days: now.weekday - 1)); // Monday
            DateTime weekEnd = weekStart.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59)); // Sunday night
            fallbackFilters['startDate'] = weekStart.toIso8601String();
            fallbackFilters['endDate'] = weekEnd.toIso8601String();
          }

// This month
          else if (lc.contains("this month") || lc.contains("bulan ini")) {
            fallbackFilters['startDate'] = DateTime(now.year, now.month, 1).toIso8601String();
            fallbackFilters['endDate'] = DateTime(now.year, now.month + 1, 0).toIso8601String();
          }


          List<String> monthNames = [
            "january", "february", "march", "april", "may", "june",
            "july", "august", "september", "october", "november", "december"
          ];
          for (int i = 0; i < monthNames.length; i++) {
            if (lc.contains(monthNames[i])) {
              int monthIndex = i + 1;
              DateTime now = DateTime.now();
              DateTime start = DateTime(now.year, monthIndex, 1);
              DateTime end = DateTime(now.year, monthIndex + 1, 0);
              fallbackFilters['startDate'] = start.toIso8601String();
              fallbackFilters['endDate'] = end.toIso8601String();
              break;
            }
          }

          final specificDateMatch = RegExp(r'(\d{1,2}) (january|february|march|april|may|june|july|august|september|october|november|december)', caseSensitive: false).firstMatch(lc);
          if (specificDateMatch != null) {
            int day = int.parse(specificDateMatch.group(1)!);
            int month = monthNames.indexOf(specificDateMatch.group(2)!.toLowerCase()) + 1;
            if (month > 0) {
              DateTime now = DateTime.now();
              DateTime date = DateTime(now.year, month, day);
              fallbackFilters['startDate'] = date.toIso8601String();
              fallbackFilters['endDate'] = date.toIso8601String();
            }
          }

          //detect salary range
          final rangeMatch = RegExp(r'rm\s?(\d+)\s?(to|-)\s?rm?\s?(\d+)', caseSensitive: false).firstMatch(lc);
          if (rangeMatch != null) {
            fallbackFilters['minSalary'] = int.tryParse(rangeMatch.group(1)!);
            fallbackFilters['maxSalary'] = int.tryParse(rangeMatch.group(3)!);
          } else {
            final moreMatch = RegExp(r'rm\s?(\d+)', caseSensitive: false).firstMatch(lc);
            if ((lc.contains("more than") || lc.contains("lebih")) && moreMatch != null) {
              fallbackFilters['minSalary'] = int.tryParse(moreMatch.group(1)!);
            }
            if ((lc.contains("less than") || lc.contains("kurang")) && moreMatch != null) {
              fallbackFilters['maxSalary'] = int.tryParse(moreMatch.group(1)!);
            }
          }

          if (lc.contains("kids") || lc.contains("baby") || lc.contains("child")) {
            fallbackFilters['jobName'] = 'babysitter';
            fallbackFilters['category'] = 'Others';
          } else if (lc.contains("bake") || lc.contains("sweets") || lc.contains("dessert")) {
            fallbackFilters['jobName'] = 'baker';
            fallbackFilters['category'] = 'Cooking';
          }

          if (fallbackFilters.isNotEmpty) {
            await fetchFilteredJobs(fallbackFilters);
          } else {
            _messages.add({"role": "assistant", "content": "Hmm... 🤔 I didn’t catch any details. Could you try again?"});
          }
        }
      } else {
        _messages.add({
          "role": "assistant",
          "content": "😕 Sorry, I couldn’t get a response. Try again later."
        });
      }
    } catch (e) {
      _messages.add({
        "role": "assistant",
        "content": "⚠️ Something went wrong. Please check your connection."
      });
    }

    setState(() {
      _loading = false;
    });
  }

  //filter jobs from firestore based on criteria
  Future<void> fetchFilteredJobs(Map<String, dynamic> filters) async {
    final snapshot = await FirebaseFirestore.instance.collection('jobs').get();
    final allDocs = snapshot.docs;

    String normalize(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), '');

    List<DocumentSnapshot> filtered = allDocs.where((doc) {
      final job = doc.data() as Map<String, dynamic>;

      final jobName = (job['jobName'] ?? '').toString();
      final jobCategory = (job['category'] ?? '').toString();
      final jobState = (job['state'] ?? '').toString();
      final jobCity = (job['city'] ?? '').toString();
      final jobSalary = (job['salary'] ?? '').toString();
      final jobStatus = (job['status'] ?? '').toString().toLowerCase();

      if (jobStatus == 'completed') return false;

      final jobNameNormalized = normalize(jobName);
      final filterJobNameNormalized = normalize(filters['jobName'] ?? '');

      if (filters.containsKey('jobName') &&
          jobNameNormalized.contains(filterJobNameNormalized)) {
        return true;
      }

      bool match = true;

      if (filters.containsKey('category') &&
          !jobCategory.toLowerCase().contains(filters['category'].toString().toLowerCase())) {
        match = false;
      }

      if (filters.containsKey('state') &&
          !jobState.toLowerCase().contains(filters['state'].toString().toLowerCase())) {
        match = false;
      }

      if (filters.containsKey('city') &&
          !jobCity.toLowerCase().contains(filters['city'].toString().toLowerCase())) {
        match = false;
      }

      if ((filters.containsKey('minSalary') || filters.containsKey('maxSalary')) &&
          jobSalary.isNotEmpty) {
        final cleanSalary = jobSalary.replaceAll(RegExp(r'[^\d]'), '');
        final numSalary = int.tryParse(cleanSalary) ?? 0;

        if (filters.containsKey('minSalary') && numSalary < filters['minSalary']) match = false;
        if (filters.containsKey('maxSalary') && numSalary > filters['maxSalary']) match = false;
      }

      final start = (job['startDate'] as Timestamp?)?.toDate();
      final end = (job['endDate'] as Timestamp?)?.toDate();

      if ((filters.containsKey('startDate') || filters.containsKey('endDate')) &&
          (start == null || end == null)) return false;

      if (filters.containsKey('startDate')) {
        final filterStart = DateTime.tryParse(filters['startDate']);
        if (filterStart != null && end!.isBefore(filterStart)) return false;
      }

      if (filters.containsKey('endDate')) {
        final filterEnd = DateTime.tryParse(filters['endDate']);
        if (filterEnd != null && start!.isAfter(filterEnd)) return false;
      }

      return match;
    }).toList();

    if (filtered.isEmpty) {
      setState(() {
        _messages.add({
          "role": "assistant",
          "content": "Oops! 😕 Unfortunately, I couldn’t find any jobs that match what you asked for. You can try again later or ask me something else!"
        });
        _jobResults.clear();
      });
      return;
    }

    setState(() {
      _jobResults = filtered;
    });
  }

  //ui
  Widget _buildMessage(Map<String, String> msg) {
    final isUser = msg['role'] == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: isUser ? Colors.green[200] : Colors.grey[300],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(msg['content'] ?? ''),
      ),
    );
  }

  Widget _typingBubble() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey[300],
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text("AI is typing... 💬"),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFA5B299),
        title: Row(
          children: const [
            Icon(Icons.smart_toy, color: Colors.black),
            SizedBox(width: 8),
            Text(
              "Chat with AI Assistant",
              style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (var msg in _messages) _buildMessage(msg),
                if (_loading) _typingBubble(),
                if (_jobResults.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      const Text("🔍 Suggested Jobs:",
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ..._jobResults.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        return Card(
                          child: ListTile(
                            title: Text(data['jobName'] ?? 'No job name'),
                            subtitle: Text("${data['category']} – ${data['state']}"),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => JobDetailsPage(job: doc),
                                ),
                              );
                            },
                          ),
                        );
                      }).toList(),
                    ],
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      hintText: "Type your message...",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: () {
                    if (_controller.text.trim().isNotEmpty) {
                      sendMessage(_controller.text.trim());
                      _controller.clear();
                    }
                  },
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}
