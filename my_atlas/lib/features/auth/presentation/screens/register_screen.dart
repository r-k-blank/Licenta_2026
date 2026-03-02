import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/datasources/auth_api_service.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  
  // Username validation
  bool _isCheckingUsername = false;
  bool? _isUsernameAvailable;
  String? _usernameError;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_onUsernameChanged);
    _emailController.addListener(_onFieldChanged);
    _passwordController.addListener(_onFieldChanged);
  }

  void _onFieldChanged() {
    setState(() {}); // Rebuild to update button state
  }

  void _onUsernameChanged() {
    final username = _nameController.text.trim();
    
    // Reset state
    setState(() {
      _isUsernameAvailable = null;
      _usernameError = null;
    });
    
    // Cancel previous timer
    _debounceTimer?.cancel();
    
    // Validate locally first
    if (username.isEmpty) {
      return;
    }
    
    if (username.length < 3) {
      setState(() {
        _usernameError = 'Username must be at least 3 characters';
      });
      return;
    }
    
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(username)) {
      setState(() {
        _usernameError = 'Only letters, numbers, and underscores allowed';
      });
      return;
    }
    
    // Debounce API call
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _checkUsernameAvailability(username);
    });
  }

  Future<void> _checkUsernameAvailability(String username) async {
    setState(() => _isCheckingUsername = true);
    
    try {
      final isAvailable = await authApiService.checkUsernameAvailability(username);
      if (mounted && _nameController.text.trim() == username) {
        setState(() {
          _isUsernameAvailable = isAvailable;
          _isCheckingUsername = false;
          _usernameError = isAvailable ? null : 'Username is already taken';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCheckingUsername = false;
        });
      }
    }
  }

  Widget _buildUsernameField() {
    return TextField(
      controller: _nameController,
      decoration: InputDecoration(
        labelText: 'Username',
        border: const OutlineInputBorder(),
        errorText: _usernameError,
        suffixIcon: _isCheckingUsername
            ? const SizedBox(
                width: 20,
                height: 20,
                child: Padding(
                  padding: EdgeInsets.all(12.0),
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : _isUsernameAvailable == true
                ? const Icon(Icons.check_circle, color: Colors.green)
                : _isUsernameAvailable == false
                    ? const Icon(Icons.cancel, color: Colors.red)
                    : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Create Account")),
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state.status == AuthStatus.authenticated) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          }

          if (state.status == AuthStatus.error) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage ?? 'Registration Error'),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildUsernameField(),
                const SizedBox(height: 16),
                TextField(
                  controller: _emailController,
                  decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(),
                    helperText: 'Minimum 6 characters',
                  ),
                  obscureText: true,
                ),
                const SizedBox(height: 24),
                
                BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, state) {
                    if (state.status == AuthStatus.loading) {
                      return const CircularProgressIndicator();
                    }
                    
                    // Allow submit if: username valid (no error, not checking, and available or not checked yet)
                    final usernameValid = _nameController.text.trim().length >= 3 &&
                        _usernameError == null &&
                        !_isCheckingUsername &&
                        (_isUsernameAvailable == true || _isUsernameAvailable == null);
                    
                    final canSubmit = usernameValid &&
                        _emailController.text.contains('@') &&
                        _passwordController.text.length >= 6;
                    
                    return ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: canSubmit ? AppColors.secondary : Colors.grey,
                        minimumSize: const Size(double.infinity, 50),
                      ),
                      onPressed: canSubmit
                          ? () {
                              context.read<AuthBloc>().add(AuthSignUpPressed(
                                email: _emailController.text,
                                password: _passwordController.text,
                                name: _nameController.text,
                              ));
                            }
                          : null,
                      child: const Text('Sign Up', style: TextStyle(color: Colors.white)),
                    );
                  },
                ),
                const SizedBox(height: 16),
                const Text(
                  'By signing up, you agree to receive a verification email.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _nameController.removeListener(_onUsernameChanged);
    _emailController.removeListener(_onFieldChanged);
    _passwordController.removeListener(_onFieldChanged);
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}