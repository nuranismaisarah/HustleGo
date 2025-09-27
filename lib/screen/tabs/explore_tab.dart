import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../job_details_page.dart';

class ExploreTab extends StatefulWidget {
  const ExploreTab({Key? key}) : super(key: key);

  @override
  State<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends State<ExploreTab> {
  String searchText = '';
  String selectedMainFilter = 'None';

  String? selectedCategory;
  String? selectedLocation;
  String? selectedSalaryRange;
  String sortDate = 'Newest';

  final List<String> categories = [
    'IT',
    'Design',
    'Education',
    'Sales',
    'Cooking',
    'Cleaning',
    'Event',
    'Writing',
    'Video',
    'Marketing',
    'Fitness',
    'Healthcare',
    'Others',
  ];

  final List<String> locations = [
    'Kuala Lumpur',
    'Selangor',
    'Johor',
    'Penang',
    'Kedah',
    'Kelantan',
    'Melaka',
    'Negeri Sembilan',
    'Pahang',
    'Perak',
    'Perlis',
    'Sabah',
    'Sarawak',
    'Terengganu',
  ];

  final List<String> salaryRanges = [
    '< RM100',
    'RM100 - RM200',
    'RM200 - RM500',
    'RM500 - RM1000',
    '> RM1000',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF8f9984),
        title: Row(
          children: const [
            Icon(Icons.explore, color: Colors.black),
            SizedBox(width: 8),
            Text(
              'Explore',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
            ),
          ],
        ),
      ),
      backgroundColor: const Color(0xFFE5D8CF),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search jobs...',
                filled: true,
                fillColor: Colors.white,
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (value) {
                setState(() {
                  searchText = value.toLowerCase();
                });
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DropdownButtonFormField<String>(
              value: selectedMainFilter == 'None' ? null : selectedMainFilter,
              decoration: _inputDecoration('Filter by...'),
              items: ['Category', 'Location', 'Salary', 'Date']
                  .map((filter) => DropdownMenuItem(value: filter, child: Text(filter)))
                  .toList(),
              onChanged: (value) {
                setState(() {
                  selectedMainFilter = value!;
                });
              },
            ),
          ),
          if (selectedMainFilter != 'None') ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _buildSubFilter(),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() {
                      searchText = '';
                      selectedMainFilter = 'None';
                      selectedCategory = null;
                      selectedLocation = null;
                      selectedSalaryRange = null;
                      sortDate = 'Newest';
                    });
                  },
                  icon: const Icon(Icons.refresh, color: Colors.red),
                  label: const Text('Reset Filters', style: TextStyle(color: Colors.red)),
                ),
              ),
            ),
          ],
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('jobs')
                  .orderBy('createdAt', descending: sortDate == 'Newest')
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs;

                final availableJobs = <QueryDocumentSnapshot>[];
                final completedJobs = <QueryDocumentSnapshot>[];

                for (var doc in docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  final name = (data['jobName'] ?? '').toString().toLowerCase();
                  final category = data['category'] ?? '';
                  final state = data['state'] ?? '';
                  final salaryStr = data['salary'] ?? '0';
                  final salary = int.tryParse(salaryStr.toString()) ?? 0;

                  final matchesSearch = searchText.isEmpty || name.contains(searchText);

                  bool matchesFilter = true;
                  if (selectedMainFilter == 'Category' && selectedCategory != null) {
                    matchesFilter = category == selectedCategory;
                  } else if (selectedMainFilter == 'Location' && selectedLocation != null) {
                    matchesFilter = state == selectedLocation;
                  } else if (selectedMainFilter == 'Salary' && selectedSalaryRange != null) {
                    switch (selectedSalaryRange) {
                      case '< RM100':
                        matchesFilter = salary < 100;
                        break;
                      case 'RM100 - RM200':
                        matchesFilter = salary >= 100 && salary <= 200;
                        break;
                      case 'RM200 - RM500':
                        matchesFilter = salary > 200 && salary <= 500;
                        break;
                      case 'RM500 - RM1000':
                        matchesFilter = salary > 500 && salary <= 1000;
                        break;
                      case '> RM1000':
                        matchesFilter = salary > 1000;
                        break;
                    }
                  }

                  if (matchesSearch && matchesFilter) {
                    if ((data['status'] ?? '') == 'completed') {
                      completedJobs.add(doc);
                    } else {
                      availableJobs.add(doc);
                    }
                  }
                }

                return ListView(
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(12.0),
                      child: Text(
                        '📌 Available Jobs',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    ...availableJobs.map((doc) => _buildJobCard(doc)).toList(),
                    const Padding(
                      padding: EdgeInsets.all(12.0),
                      child: Text(
                        '✅ Completed Jobs',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    ...completedJobs.map((doc) => _buildJobCard(doc)).toList(),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJobCard(QueryDocumentSnapshot jobDoc) {
    final job = jobDoc.data() as Map<String, dynamic>;
    final createdAt = (job['createdAt'] as Timestamp?)?.toDate();

    final salary = job['salary'] ?? '0';
    final salaryType = job['salaryType'] ?? '/day'; // 👈 Added

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => JobDetailsPage(job: jobDoc),
          ),
        );
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                job['jobName'] ?? 'Unnamed',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text('Category: ${job['category'] ?? '-'}'),
              Text('Location: ${job['city'] ?? '-'}, ${job['state'] ?? '-'}'),
              Text('Salary: RM $salary $salaryType'), // 👈 Updated display
              if (createdAt != null)
                Text(
                  'Posted on: ${DateFormat('dd MMM yyyy').format(createdAt)}',
                  style: const TextStyle(fontSize: 12),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubFilter() {
    switch (selectedMainFilter) {
      case 'Category':
        return DropdownButtonFormField<String>(
          value: selectedCategory,
          decoration: _inputDecoration('Select category'),
          items: categories.map((cat) => DropdownMenuItem(value: cat, child: Text(cat))).toList(),
          onChanged: (value) {
            setState(() {
              selectedCategory = value;
            });
          },
        );
      case 'Location':
        return DropdownButtonFormField<String>(
          value: selectedLocation,
          decoration: _inputDecoration('Select location'),
          items: locations.map((loc) => DropdownMenuItem(value: loc, child: Text(loc))).toList(),
          onChanged: (value) {
            setState(() {
              selectedLocation = value;
            });
          },
        );
      case 'Salary':
        return DropdownButtonFormField<String>(
          value: selectedSalaryRange,
          decoration: _inputDecoration('Select salary range'),
          items: salaryRanges.map((range) => DropdownMenuItem(value: range, child: Text(range))).toList(),
          onChanged: (value) {
            setState(() {
              selectedSalaryRange = value;
            });
          },
        );
      case 'Date':
        return DropdownButtonFormField<String>(
          value: sortDate,
          decoration: _inputDecoration('Sort by'),
          items: ['Newest', 'Oldest'].map((sort) => DropdownMenuItem(value: sort, child: Text(sort))).toList(),
          onChanged: (value) {
            setState(() {
              sortDate = value!;
            });
          },
        );
      default:
        return const SizedBox.shrink();
    }
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}
