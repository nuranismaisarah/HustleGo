import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'tabs/home_tab.dart';
import 'tabs/explore_tab.dart';
import 'tabs/created_jobs_page.dart';
import 'tabs/applied_jobs_page.dart';
import 'tabs/profile_tab.dart';
import 'tabs/chat_tab.dart';
import 'login_screen.dart';
import 'tabs/creator_profile_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  String _userRole = 'freelancer'; // default until loaded
  bool _roleLoaded = false;

  final Color backgroundColor = const Color(0xFFE5D8CF);
  final Color appBarAndNavColor = const Color(0xFF8f9984);
  final Color buttonColor = const Color(0xFFA5B299);

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  void initState() {
    super.initState();
    _loadUserRole();
  }

  Future<void> _loadUserRole() async {
    final current = FirebaseAuth.instance.currentUser;
    if (current == null) {
      setState(() {
        _userRole = 'freelancer';
        _roleLoaded = true;
      });
      return;
    }
    final doc = await FirebaseFirestore.instance.collection('users').doc(current.uid).get();
    if (doc.exists && doc.data()!.containsKey('role')) {
      setState(() {
        _userRole = doc.data()!['role'] as String;
        _roleLoaded = true;
      });
    } else {
      setState(() {
        _userRole = 'freelancer';
        _roleLoaded = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> _screens = [
      HomeTab(
        onExplorePressed: () {
          _onItemTapped(1);
        },
        buttonColor: buttonColor,
      ),
      ExploreTab(),
      (_userRole == 'job_creator') ? const CreatedJobsPage() : const AppliedJobsPage(),
      const ChatTab(),
      (_userRole == 'job_creator')
          ? const ProfileCreatorTab()   // kalau job_creator
          : const ProfileTab(),         // kalau freelancer
    ];

    final currentUser = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: appBarAndNavColor,
        title: Image.asset(
          'assets/logo2.png',
          height: 40,
        ),
        centerTitle: false,
        toolbarHeight: 60,
        actions: _selectedIndex == 4
            ? [
          PopupMenuButton<String>(
            icon: const Icon(Icons.settings, color: Colors.white),
            onSelected: (value) async {
              if (value == 'logout') {
                await FirebaseAuth.instance.signOut();
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                        (route) => false,
                  );
                }
              } else if (value == 'delete') {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text(
                      'Warning!',
                      style: TextStyle(color: Colors.red),
                    ),
                    content: const Text(
                      'If you delete your account, all your data will be permanently removed. Are you sure you want to continue?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('No'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text(
                          'Yes, Delete',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  final user = FirebaseAuth.instance.currentUser;
                  if (user != null) {
                    await FirebaseFirestore.instance.collection('users').doc(user.uid).delete();
                    await user.delete();
                    if (context.mounted) {
                      Navigator.of(context).pushReplacementNamed('/login');
                    }
                  }
                }
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(
                value: 'logout',
                child: Text('Logout'),
              ),
              const PopupMenuItem<String>(
                value: 'delete',
                child: Text('Delete Account'),
              ),
            ],
          )
        ]
            : null,
      ),
      body: _roleLoaded ? _screens[_selectedIndex] : const Center(child: CircularProgressIndicator()),
      bottomNavigationBar: currentUser == null
          ? _buildBottomNav(0)
          : StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .where('participants', arrayContains: currentUser.uid)
            .snapshots(),
        builder: (context, snapshot) {
          int unreadCount = 0;

          if (snapshot.hasData) {
            for (var doc in snapshot.data!.docs) {
              final data = doc.data() as Map<String, dynamic>;
              unreadCount += (data['unread_${currentUser.uid}'] ?? 0) as int;
            }
          }

          return _buildBottomNav(unreadCount);
        },
      ),
    );
  }

  BottomNavigationBar _buildBottomNav(int unreadCount) {
    return BottomNavigationBar(
      currentIndex: _selectedIndex,
      onTap: _onItemTapped,
      backgroundColor: appBarAndNavColor,
      type: BottomNavigationBarType.fixed,
      selectedItemColor: Colors.black,
      unselectedItemColor: Colors.black54,
      items: [
        const BottomNavigationBarItem(
          icon: Icon(Icons.home),
          label: 'Home',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.explore),
          label: 'Explore',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.work),
          label: 'My Job',
        ),
        BottomNavigationBarItem(
          icon: Stack(
            children: [
              const Icon(Icons.chat_bubble_outline),
              if (unreadCount > 0)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      '$unreadCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          label: 'Chat',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.person),
          label: 'Profile',
        ),
      ],
    );
  }
}
