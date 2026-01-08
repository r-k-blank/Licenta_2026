import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/auth/domain/repositories/auth_repository.dart';
import 'package:my_atlas/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:my_atlas/features/auth/presentation/bloc/auth_event.dart';
import '../../../../core/constants/app_colors.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isPrivate = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCurrentSettings();
  }

  Future<void> _loadCurrentSettings() async {
    final user = context.read<AuthRepository>().currentUser;
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.id)
        .get();

    if (mounted) {
      setState(() {
        _isPrivate = doc.data()?['isPrivate'] ?? false;
        _isLoading = false;
      });
    }
  }

  Future<void> _togglePrivacy(bool value) async {
    setState(() => _isPrivate = value);
    // Cast la implementare pentru a accesa metoda setPrivacy (dacă nu e în interfață)
    // Ideal ar fi să fie în interfață, dar pentru rapiditate:
    final authRepo = context.read<AuthRepository>();
    // Asumăm că ai adăugat metoda în AuthRepositoryImpl cum am zis mai sus
    // Dacă repo-ul tău e abstract, va trebui să adaugi metoda în interfață întâi.
    // Aici fac un call direct la Firestore pentru simplitate în demo:
    await (authRepo as dynamic).setPrivacy(value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Settings",
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  "Account Privacy",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  title: const Text("Private Account"),
                  subtitle: Text(
                    _isPrivate
                        ? "Only people you approve can see your photos and videos."
                        : "Anyone can see your photos and videos.",
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  value: _isPrivate,
                  activeColor: AppColors.secondary,
                  onChanged: _togglePrivacy,
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text(
                    "Log Out",
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    context.read<AuthBloc>().add(AuthLogoutPressed());
                    Navigator.popUntil(context, (route) => route.isFirst);
                  },
                ),
              ],
            ),
    );
  }
}
