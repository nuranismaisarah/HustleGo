import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

class EditProfileJobCreatorScreen extends StatefulWidget {
  final String userId;
  const EditProfileJobCreatorScreen({super.key, required this.userId});

  @override
  State<EditProfileJobCreatorScreen> createState() => _EditProfileJobCreatorScreenState();
}

class _EditProfileJobCreatorScreenState extends State<EditProfileJobCreatorScreen> {
  final _formKey = GlobalKey<FormState>();

  final _companyNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _emailController = TextEditingController();

  File? _pickedImage;
  String? _imageUrl;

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
        _companyNameController.text = data['companyName'] ?? '';
        _phoneController.text = data['phone'] ?? '';
        _addressController.text = data['address'] ?? '';
        _descriptionController.text = data['description'] ?? '';
        _emailController.text = FirebaseAuth.instance.currentUser?.email ?? '';
        _imageUrl = data['profileImage'];
      });
    }
  }

  Future<void> saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final data = {
      'email': _emailController.text,
      'companyName': _companyNameController.text,
      'phone': _phoneController.text,
      'address': _addressController.text,
      'description': _descriptionController.text,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Job Creator Profile'),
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
                          ? const Icon(Icons.business, size: 50)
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
                controller: _companyNameController,
                decoration: const InputDecoration(labelText: 'Company / Business Name'),
                validator: (value) => value!.isEmpty ? 'Enter your business name' : null,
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
                controller: _addressController,
                decoration: const InputDecoration(labelText: 'Address (optional)'),
              ),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(labelText: 'Business Description'),
                maxLines: 3,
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
