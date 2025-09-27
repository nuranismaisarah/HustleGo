// add_job_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AddJobPage extends StatefulWidget {
  const AddJobPage({Key? key}) : super(key: key);

  @override
  State<AddJobPage> createState() => _AddJobPageState();
}

class _AddJobPageState extends State<AddJobPage> {
  final _formKey = GlobalKey<FormState>(); //key to validate form
  final _auth = FirebaseAuth.instance; //firebase authentication instance

  //variables untuk simpan data input dari user
  String jobName = '';
  String experience = '';
  String salary = '';
  String salaryType = '/day';
  String selectedCategory = 'Education';
  String selectedState = 'Kuala Lumpur';
  String selectedCity = 'Cheras';
  DateTimeRange? selectedDateRange;
  TimeOfDay? startTime;
  TimeOfDay? endTime;

  final categories = ['IT', 'Design', 'Education', 'Sales', 'Cooking', 'Cleaning', 'Event', 'Writing', 'Video', 'Marketing', 'Fitness', 'Healthcare', 'Others'];
  final salaryTypes = ['/hour', '/day', '/month', '/project'];

  final statesWithCities = {
    'Kuala Lumpur': ['Cheras', 'Setapak', 'Wangsa Maju'],
    'Selangor': ['Shah Alam', 'Petaling Jaya', 'Subang Jaya', 'Hulu Langat', 'Klang', 'Gombak', 'Kuala Langat', 'Sepang', 'Kuala Selangor', 'Hulu Selangor', 'Sabak Bernam'],
    'Johor': ['Johor Bahru', 'Batu Pahat', 'Kluang', 'Kulai', 'Muar', 'Kota Tinggi', 'Segamat', 'Pontian', 'Tangkak', 'Mersing'],
    'Penang': ['George Town', 'Bayan Lepas', 'Butterworth'],
    'Melaka': ['Melaka Tengah', 'Alor Gajah', 'Jasin'],
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF8F9984),
        title: const Text('Create Job', style: TextStyle(color: Colors.black)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _buildTextField(label: 'Job Name', onChanged: (val) => jobName = val),
              const SizedBox(height: 10),
              _buildDropdown('Category', categories, selectedCategory, (val) {
                setState(() => selectedCategory = val!);
              }),
              const SizedBox(height: 10),
              _buildDropdown('State', statesWithCities.keys.toList(), selectedState, (val) {
                setState(() {
                  selectedState = val!;
                  selectedCity = statesWithCities[selectedState]!.first;
                });
              }),
              const SizedBox(height: 10),
              _buildDropdown('City', statesWithCities[selectedState]!, selectedCity, (val) {
                setState(() => selectedCity = val!);
              }),
              const SizedBox(height: 10),
              _buildDateRangePicker(context),
              const SizedBox(height: 10),
              _buildTimePicker(context, 'Start Time', true),
              const SizedBox(height: 10),
              _buildTimePicker(context, 'End Time', false),
              const SizedBox(height: 10),
              _buildTextField(label: 'Experience Required', onChanged: (val) => experience = val),
              const SizedBox(height: 10),
              _buildTextField(label: 'Salary (RM)', onChanged: (val) => salary = val, keyboardType: TextInputType.number),
              const SizedBox(height: 10),
              _buildDropdown('Salary Type', salaryTypes, salaryType, (val) {
                setState(() => salaryType = val!);
              }),
              const SizedBox(height: 20),

             //button cancel & submit
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.grey),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFA5B299)),
                      onPressed: _submitJob,
                      child: const Text('Submit'),
                    ),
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
    required Function(String) onChanged,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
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
      value: value,
      items: items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
      onChanged: onChanged,
      decoration: const InputDecoration(
        labelText: 'Select',
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(),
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
          firstDate: DateTime.now(),
          lastDate: DateTime(2100),
        );
        if (picked != null) setState(() => selectedDateRange = picked);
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
        final picked = await showTimePicker(context: context, initialTime: TimeOfDay.now());
        if (picked != null) setState(() => isStart ? startTime = picked : endTime = picked);
      },
    );
  }

  //function to submit data job to firebase
  Future<void> _submitJob() async {
    if (!_formKey.currentState!.validate() ||
        selectedDateRange == null || startTime == null || endTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all required fields')),
      );
      return;
    }

    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Not logged in');

      await FirebaseFirestore.instance.collection('jobs').add({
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
        'userId': user.uid,
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Job posted successfully')));
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error creating job: $e')));
    }
  }
}
