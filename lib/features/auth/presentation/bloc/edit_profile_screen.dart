import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../../../features/auth/presentation/bloc/auth_event.dart';

class EditProfileScreen extends StatefulWidget {
  // 👇 1. Adăugăm parametri pentru a primi datele curente
  final String? currentName;
  final String? currentPhotoData;

  const EditProfileScreen({
    super.key,
    this.currentName,
    this.currentPhotoData,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController _nameController;
  File? _selectedImage;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    // 👇 2. Inițializăm cu datele primite, nu cu cele vechi din Auth
    _nameController = TextEditingController(text: widget.currentName ?? '');
  }

  Future<void> _pickImage() async {
  final picker = ImagePicker();
  final pickedFile = await picker.pickImage(
    source: ImageSource.gallery,
    maxWidth: 800, // Mai bine pentru Cloudinary
    imageQuality: 70,
  );

  if (pickedFile != null) {
    setState(() {
      _selectedImage = File(pickedFile.path);
    });
  }
}

  Future<void> _saveProfile() async {
  setState(() => _isUploading = true);

  try {
    context.read<AuthBloc>().add(
      AuthUpdateProfile(
        name: _nameController.text,
        // Trimitem CALEA către fișierul local, Repository-ul se va ocupa de upload
        photoPath: _selectedImage?.path, 
      ),
    );

    // Așteptăm puțin să se facă upload-ul (în BLoC ar fi mai bine, dar păstrăm structura ta)
    await Future.delayed(const Duration(seconds: 3));

    if (mounted) Navigator.pop(context);
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
  } finally {
    if (mounted) setState(() => _isUploading = false);
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Edit Profile"),
        actions: [
          IconButton(
            icon: const Icon(Icons.check, color: AppColors.secondary),
            onPressed: _isUploading ? null : _saveProfile,
          )
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            Center(
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: _pickImage,
                    child: CircleAvatar(
                      radius: 60,
                      backgroundColor: Colors.grey.shade200,
                      // 👇 3. Afișăm corect: Local -> Current (Base64/Url) -> Default
                      backgroundImage: _selectedImage != null
                          ? FileImage(_selectedImage!)
                          : _getImageProvider(widget.currentPhotoData),
                      child: (_selectedImage == null && widget.currentPhotoData == null)
                          ? const Icon(Icons.person, size: 60, color: Colors.grey)
                          : null,
                    ),
                  ),
                  Positioned(
                    bottom: 0, right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(color: AppColors.secondary, shape: BoxShape.circle),
                      child: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: "Nickname", border: OutlineInputBorder()),
            ),
            if (_isUploading) ...[
              const SizedBox(height: 20),
              const CircularProgressIndicator(),
            ]
          ],
        ),
      ),
    );
  }

  ImageProvider? _getImageProvider(String? url) {
    if (url == null) return null;
    if (url.startsWith('http')) return NetworkImage(url);
    try {
      return MemoryImage(base64Decode(url));
    } catch (e) {
      return null;
    }
  }
}