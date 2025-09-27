import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

class EditProfileScreen extends StatefulWidget {
  final String userId;
  const EditProfileScreen({super.key, required this.userId});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final _fullNameController = TextEditingController();
  final _dobController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressUnitController = TextEditingController();
  final _postcodeController = TextEditingController();
  final _skillsController = TextEditingController();
  final _experienceController = TextEditingController();
  final _emailController = TextEditingController();

  String? selectedState;
  String? selectedCity;
  String? _selectedGender;

  File? _pickedImage;
  String? _imageUrl;

  Map<String, bool> _languageOptions = {
    'Malay': false,
    'English': false,
    'Mandarin': false,
    'Tamil': false,
    'Others': false,
  };

  final Map<String, List<String>> malaysia = {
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

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  Future<void> loadProfile() async {
    final doc = await FirebaseFirestore.instance.collection('users').doc(widget.userId).get();
    if (doc.exists) {
      final data = doc.data()!;
      setState(() {
        _fullNameController.text = data['fullName'] ?? '';
        _dobController.text = data['dateOfBirth'] ?? '';
        _phoneController.text = data['phone'] ?? '';
        _addressUnitController.text = data['addressUnit'] ?? '';
        _postcodeController.text = data['postcode'] ?? '';
        _skillsController.text = data['skills'] ?? '';
        _experienceController.text = data['experience'] ?? '';
        _emailController.text = FirebaseAuth.instance.currentUser?.email ?? '';
        _imageUrl = data['profileImage'];

        _selectedGender = (data['gender'] != null && ['Male', 'Female'].contains(data['gender'])) ? data['gender'] : null;

        selectedState = (data['state'] != null && malaysia.containsKey(data['state'])) ? data['state'] : null;
        selectedCity = (selectedState != null &&
            data['city'] != null &&
            malaysia[selectedState]!.contains(data['city']))
            ? data['city']
            : null;

        if (data['languages'] != null && data['languages'] is List) {
          List<dynamic> langs = data['languages'];
          for (var key in _languageOptions.keys) {
            _languageOptions[key] = langs.contains(key);
          }
        }
      });
    }
  }

  Future<void> saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    List<String> selectedLanguages = _languageOptions.entries
        .where((entry) => entry.value)
        .map((entry) => entry.key)
        .toList();

    final data = {
      'email': _emailController.text,
      'fullName': _fullNameController.text,
      'dateOfBirth': _dobController.text,
      'phone': _phoneController.text,
      'addressUnit': _addressUnitController.text,
      'state': selectedState ?? '',
      'city': selectedCity ?? '',
      'postcode': _postcodeController.text,
      'skills': _skillsController.text,
      'experience': _experienceController.text,
      'languages': selectedLanguages,
      'gender': _selectedGender ?? '',
    };

    if (_imageUrl != null) {
      data['profileImage'] = _imageUrl as String;
    }

    try {
      await FirebaseFirestore.instance.collection('users').doc(widget.userId).update(data);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved!')));
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> pickAndUploadImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      final imageFile = File(pickedFile.path);
      final fileSizeInBytes = await imageFile.length();
      final fileSizeInMB = fileSizeInBytes / (1024 * 1024);

      if (fileSizeInMB > 10) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Image too large (${fileSizeInMB.toStringAsFixed(2)} MB).')));
        return;
      }

      setState(() => _pickedImage = imageFile);

      final uploadedUrl = await uploadImageToCloudinary(imageFile);
      if (uploadedUrl != null) {
        setState(() {
          _imageUrl = uploadedUrl;
          _pickedImage = null;
        });

        await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({'profileImage': _imageUrl});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile picture updated!')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Image upload failed')));
      }
    }
  }

  Future<String?> uploadImageToCloudinary(File imageFile) async {
    const cloudName = 'dip61wogg';
    const uploadPreset = 'profile';

    final uri = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = uploadPreset
      ..files.add(await http.MultipartFile.fromPath('file', imageFile.path));

    final response = await request.send();
    if (response.statusCode == 200) {
      final resData = jsonDecode(await response.stream.bytesToString());
      return resData['secure_url'];
    } else {
      print('Upload failed: ${response.statusCode}');
      return null;
    }
  }

  bool isAgeValid(String dobText) {
    try {
      final dob = DateFormat('dd/MM/yyyy').parse(dobText);
      final now = DateTime.now();
      final age = now.year - dob.year - ((now.month < dob.month || (now.month == dob.month && now.day < dob.day)) ? 1 : 0);
      return age >= 15;
    } catch (e) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        backgroundColor: const Color(0xFF8f9984),
      ),
      backgroundColor: const Color(0xFFE5D8CF),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 50,
                      backgroundImage: _pickedImage != null
                          ? FileImage(_pickedImage!)
                          : (_imageUrl != null ? NetworkImage(_imageUrl!) : null) as ImageProvider?,
                      child: (_imageUrl == null && _pickedImage == null)
                          ? const Icon(Icons.person, size: 50)
                          : null,
                    ),
                    TextButton.icon(
                      onPressed: pickAndUploadImage,
                      icon: const Icon(Icons.upload),
                      label: const Text('Change Picture'),
                    ),
                  ],
                ),
              ),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                readOnly: true,
              ),
              TextFormField(
                controller: _fullNameController,
                decoration: const InputDecoration(labelText: 'Full Name'),
                validator: (value) => value!.isEmpty ? 'Enter your name' : null,
              ),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Gender'),
                value: _selectedGender,
                items: ['Male', 'Female']
                    .map((gender) => DropdownMenuItem(value: gender, child: Text(gender)))
                    .toList(),
                onChanged: (value) => setState(() => _selectedGender = value),
              ),
              TextFormField(
                controller: _dobController,
                decoration: const InputDecoration(labelText: 'Date of Birth'),
                readOnly: true,
                validator: (value) => value == null || value.isEmpty
                    ? 'Please enter your date of birth'
                    : (!isAgeValid(value) ? 'You must be at least 15 years old' : null),
                onTap: () async {
                  final pickedDate = await showDatePicker(
                    context: context,
                    initialDate: DateTime(2000),
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                  );
                  if (pickedDate != null) {
                    _dobController.text = DateFormat('dd/MM/yyyy').format(pickedDate);
                  }
                },
              ),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(labelText: 'Phone Number'),
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Enter phone number';
                  if (!RegExp(r'^\d{10,11}$').hasMatch(value)) return 'Phone number must be 10–11 digits';
                  return null;
                },
              ),
              TextFormField(
                controller: _addressUnitController,
                decoration: const InputDecoration(labelText: 'Address Unit'),
              ),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'State'),
                value: selectedState,
                items: malaysia.keys.map((state) => DropdownMenuItem(value: state, child: Text(state))).toList(),
                onChanged: (value) {
                  setState(() {
                    selectedState = value;
                    selectedCity = null;
                  });
                },
              ),
              if (selectedState != null)
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'City'),
                  value: selectedCity,
                  items: malaysia[selectedState]!.map((city) => DropdownMenuItem(value: city, child: Text(city))).toList(),
                  onChanged: (value) => setState(() => selectedCity = value),
                ),
              TextFormField(
                controller: _postcodeController,
                decoration: const InputDecoration(labelText: 'Postcode'),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) return null;
                  if (!RegExp(r'^\d{5}$').hasMatch(value)) return 'Postcode must be 5 digits';
                  return null;
                },
              ),
              TextFormField(
                controller: _skillsController,
                decoration: const InputDecoration(labelText: 'Skills'),
              ),
              TextFormField(
                controller: _experienceController,
                decoration: const InputDecoration(labelText: 'Experience'),
              ),
              const SizedBox(height: 20),
              const Text('Languages You Know', style: TextStyle(fontWeight: FontWeight.bold)),
              Column(
                children: _languageOptions.keys.map((lang) {
                  return CheckboxListTile(
                    title: Text(lang),
                    value: _languageOptions[lang],
                    onChanged: (bool? value) {
                      setState(() {
                        _languageOptions[lang] = value ?? false;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: saveProfile,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFA5B299)),
                child: const Text('Save Profile'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
