import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class EditJobScreen extends StatefulWidget {
  final String jobId;

  const EditJobScreen({Key? key, required this.jobId}) : super(key: key);

  @override
  State<EditJobScreen> createState() => _EditJobScreenState();
}

class _EditJobScreenState extends State<EditJobScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _loading = true;

  final categories = ['IT', 'Design', 'Education', 'Sales', 'Cooking', 'Cleaning', 'Event', 'Writing', 'Video', 'Marketing', 'Fitness', 'Healthcare', 'Others'];

  final salaryTypes = ['/hour', '/day', '/month', '/project'];

  final statesWithCities = {
    'Kuala Lumpur': ['Cheras', 'Setapak', 'Wangsa Maju'],
    'Selangor': ['Shah Alam', 'Petaling Jaya', 'Subang Jaya', 'Hulu Langat', 'Klang', 'Gombak', 'Kuala Langat', 'Sepang', 'Kuala Selangor', 'Hulu Selangor', 'Sabak Bernam'],
    'Johor': ['Johor Bahru', 'Batu Pahat', 'Kluang', 'Kulai', 'Muar', 'Kota Tinggi', 'Segamat', 'Pontian', 'Tangkak', 'Mersing'],
    'Penang': ['George Town', 'Bayan Lepas', 'Butterworth', 'Timur Laut Pulau Pinang', 'Seberang Perai Tengah', 'Seberang Perai Utara', 'Barat Daya Pulau Pinang', 'Seberang Perai Selatan'],
    'Kedah': ['Sungai Petani', 'Alor Setar', 'Kulim', 'Kubang Pasu', 'Baling', 'Pendang', 'Langkawi', 'Yan', 'Sik', 'Padang Terap', 'Pokok Sena', 'Bandar Baharu'],
    'Kelantan': ['Kota Bharu', 'Pasir Mas', 'Tumpat', 'Bachok', 'Tanah Merah', 'Pasir Puteh', 'Kuala Krai', 'Machang', 'Gua Musang', 'Jeli', 'Lojing'],
    'Melaka': ['Melaka Tengah', 'Alor Gajah', 'Jasin'],
    'Negeri Sembilan': ['Seremban', 'Jempol', 'Port Dickson', 'Tampin', 'Kuala Pilah', 'Rembau', 'Jelebu'],
    'Pahang': ['Kuantan', 'Temerloh', 'Bentong', 'Maran', 'Rompin', 'Pekan', 'Bera', 'Raub', 'Jerantut', 'Lipis', 'Cameron Highlands'],
    'Perak': ['Kinta', 'Larut', 'Matang', 'Selama', 'Manjung', 'Hilir Perak', 'kerian', 'Batang Padang', 'Kuala Kangsar', 'Perak Tengah', 'Hulu Perak', 'Kampar', 'Bagan Datuk'],
    'Perlis': ['Perlis'],
    'Sabah': ['Kota Kinabalu', 'Tawau', 'Sandakan', 'Lahad Datu', 'Keningau', 'Kinabatangan', 'Semporna', 'Ranau', 'Kota Belud', 'Kudat', 'Tambunan'],
    'Sarawak': ['Kuching', 'Miri', 'Sibu', 'Bintulu', 'Serian', 'kota Samarahan', 'Sri Aman', 'Betong', 'Kapit', 'Saratok'],
    'Terengganu': ['Kuala Terengganu', 'Kemaman', 'Dungun', 'Besut', 'Marang', 'Hulu Terengganu', 'Setiu'],
  };

  String jobName = '';
  String experience = '';
  String salary = '';
  String selectedCategory = 'Education';
  String selectedState = 'Kuala Lumpur';
  String selectedCity = 'Cheras';
  String salaryType = '/day';

  DateTimeRange? selectedDateRange;
  TimeOfDay? startTime;
  TimeOfDay? endTime;

  @override
  void initState() {
    super.initState();
    fetchJobDetails();
  }

  Future<void> fetchJobDetails() async {
    try {
      final doc = await FirebaseFirestore.instance.collection('jobs').doc(widget.jobId).get();
      if (!doc.exists) throw Exception('Job not found');
      final data = doc.data()!;

      setState(() {
        jobName = data['jobName'] ?? '';
        experience = data['experience'] ?? '';
        salary = data['salary'] ?? '';
        selectedCategory = categories.contains(data['category']) ? data['category'] : categories.first;
        selectedState = statesWithCities.containsKey(data['state']) ? data['state'] : statesWithCities.keys.first;
        selectedCity = statesWithCities[selectedState]!.contains(data['city']) ? data['city'] : statesWithCities[selectedState]!.first;
        salaryType = salaryTypes.contains(data['salaryType']) ? data['salaryType'] : salaryTypes.first;

        final startDate = (data['startDate'] as Timestamp?)?.toDate();
        final endDate = (data['endDate'] as Timestamp?)?.toDate();
        if (startDate != null && endDate != null) {
          selectedDateRange = DateTimeRange(start: startDate, end: endDate);
        }

        startTime = _parseTime(data['startTime']);
        endTime = _parseTime(data['endTime']);

        _loading = false;
      });
    } catch (e) {
      print('Error fetching job details: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error loading job: $e')));
        Navigator.pop(context);
      }
    }
  }

  TimeOfDay? _parseTime(String? timeStr) {
    if (timeStr == null || timeStr.isEmpty) return null;
    final parts = timeStr.split(':');
    if (parts.length < 2) return null;
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  Future<void> _updateJob() async {
    if (_formKey.currentState!.validate() &&
        selectedDateRange != null &&
        startTime != null &&
        endTime != null) {
      try {
        await FirebaseFirestore.instance.collection('jobs').doc(widget.jobId).update({
          'jobName': jobName,
          'category': selectedCategory,
          'state': selectedState,
          'city': selectedCity,
          'startDate': Timestamp.fromDate(selectedDateRange!.start),
          'endDate': Timestamp.fromDate(selectedDateRange!.end),
          'startTime': startTime!.format(context),
          'endTime': endTime!.format(context),
          'experience': experience,
          'salary': salary,
          'salaryType': salaryType,
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Job updated successfully')),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating job: $e')),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all required fields')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Job'), backgroundColor: const Color(0xFFA5B299)),
      backgroundColor: const Color(0xFFE5D8CF),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _buildTextField(label: 'Job Name', initialValue: jobName, onChanged: (val) => jobName = val),
              const SizedBox(height: 10),
              _buildDropdown('Category', categories, selectedCategory, (val) => setState(() => selectedCategory = val!)),
              const SizedBox(height: 10),
              _buildDropdown('State', statesWithCities.keys.toList(), selectedState, (val) {
                setState(() {
                  selectedState = val!;
                  selectedCity = statesWithCities[selectedState]!.first;
                });
              }),
              const SizedBox(height: 10),
              _buildDropdown('City', statesWithCities[selectedState]!, selectedCity, (val) => setState(() => selectedCity = val!)),
              const SizedBox(height: 10),
              _buildDateRangePicker(context),
              const SizedBox(height: 10),
              _buildTimePicker(context, 'Start Time', true),
              const SizedBox(height: 10),
              _buildTimePicker(context, 'End Time', false),
              const SizedBox(height: 10),
              _buildTextField(label: 'Experience Required', initialValue: experience, onChanged: (val) => experience = val),
              const SizedBox(height: 10),
              _buildTextField(label: 'Salary (RM)', initialValue: salary, onChanged: (val) => salary = val, keyboardType: TextInputType.number),
              const SizedBox(height: 10),
              _buildDropdown('Salary Type', salaryTypes, salaryType, (val) => setState(() => salaryType = val!)),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.grey),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFA5B299)),
                    onPressed: _updateJob,
                    child: const Text('Update'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required String initialValue,
    required Function(String) onChanged,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      initialValue: initialValue,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: const OutlineInputBorder(),
      ),
      keyboardType: keyboardType,
      onChanged: onChanged,
      validator: (value) => value == null || value.isEmpty ? 'Please enter $label' : null,
    );
  }

  Widget _buildDropdown(String label, List<String> items, String value, Function(String?) onChanged) {
    return DropdownButtonFormField<String>(
      value: items.contains(value) ? value : null,
      items: items.map((e) => DropdownMenuItem(child: Text(e), value: e)).toList(),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _buildDateRangePicker(BuildContext context) {
    return ListTile(
      tileColor: Colors.white,
      title: Text(
        selectedDateRange == null
            ? 'Select Date Range'
            : '${DateFormat('dd MMM yyyy').format(selectedDateRange!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange!.end)}',
      ),
      trailing: const Icon(Icons.calendar_today),
      onTap: () async {
        final picked = await showDateRangePicker(
          context: context,
          initialDateRange: selectedDateRange,
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          setState(() => selectedDateRange = picked);
        }
      },
    );
  }

  Widget _buildTimePicker(BuildContext context, String label, bool isStart) {
    TimeOfDay? time = isStart ? startTime : endTime;
    return ListTile(
      tileColor: Colors.white,
      title: Text(time == null ? label : '$label: ${time.format(context)}'),
      trailing: const Icon(Icons.access_time),
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: time ?? TimeOfDay.now(),
        );
        if (picked != null) {
          setState(() {
            if (isStart) startTime = picked;
            else endTime = picked;
          });
        }
      },
    );
  }
}
