import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'front-end/register_pageFE.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final usernameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  bool _isRegistering = false;

  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

  String? _validateUsername(String username) {
    if (username.isEmpty) {
      return 'Username is required.';
    }
    if (username.length < 5) {
      return 'Username must be at least 5 characters.';
    }
    if (!RegExp(r'^[A-Za-z0-9_]+$').hasMatch(username)) {
      return 'Username can contain only letters, numbers, and underscores.';
    }
    if (!RegExp(r'[A-Z]').hasMatch(username)) {
      return 'Username must include at least one uppercase letter.';
    }
    if (!RegExp(r'\d').hasMatch(username)) {
      return 'Username must include at least one number.';
    }
    return null;
  }

  String? _validateEmail(String email) {
    if (email.isEmpty) {
      return 'Email is required.';
    }
    if (!RegExp(r'^[A-Za-z0-9._%+-]+@gmail\.com$').hasMatch(email)) {
      return 'Only @gmail.com email is allowed.';
    }
    return null;
  }

  String? _validatePassword(String password) {
    if (password.isEmpty) {
      return 'Password is required.';
    }
    if (password.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password) ||
        !RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      return 'Password must include uppercase, lowercase, number, and symbol.';
    }
    return null;
  }

  Future<void> register() async {
    if (_isRegistering) return;

    final username = usernameController.text.trim();
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;

    final usernameError = _validateUsername(username);
    if (usernameError != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(usernameError)),
      );
      return;
    }

    final emailError = _validateEmail(email);
    if (emailError != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(emailError)),
      );
      return;
    }

    final passwordError = _validatePassword(password);
    if (passwordError != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(passwordError)),
      );
      return;
    }

    if (password != confirmPassword) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Passwords do not match!")),
      );
      return;
    }

    setState(() {
      _isRegistering = true;
    });

    try {
      final existingUsername = await FirebaseFirestore.instance
          .collection('users')
          .where('usernameLower', isEqualTo: username.toLowerCase())
          .limit(1)
          .get();

      if (existingUsername.docs.isNotEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Username already exists.')),
        );
        return;
      }

      final userCredential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = userCredential.user;
      if (user == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registration Failed')),
        );
        return;
      }

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'username': username,
        'usernameLower': username.toLowerCase(),
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await FirebaseAuth.instance.signOut();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Registration successful. Please login.')),
      );
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      final friendly = switch (e.code) {
        'email-already-in-use' =>
          'This email is already registered. Please login.',
        'invalid-email' => 'Enter a valid email address.',
        'weak-password' => 'Choose a stronger password.',
        'operation-not-allowed' =>
          'Email/password sign-up is not enabled in Firebase.',
        'network-request-failed' =>
          'Network error. Check your connection and try again.',
        _ => 'Unable to create your account. Please try again.',
      };

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendly)),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;

      final friendly = switch (e.code) {
        'permission-denied' =>
          'Firebase denied saving your profile. Check Firestore rules.',
        'unavailable' ||
        'network-request-failed' =>
          'Network error. Check your connection and try again.',
        'failed-precondition' =>
          'Firebase is not ready for this operation. Check its configuration.',
        _ => 'Unable to save your profile. Please try again.',
      };

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendly)),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isRegistering = false;
        });
      }
    }
  }

  void navigateToLogin() {
    Navigator.pop(context);
  }

  void togglePasswordVisibility() {
    setState(() {
      _isPasswordVisible = !_isPasswordVisible;
    });
  }

  void toggleConfirmPasswordVisibility() {
    setState(() {
      _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
    });
  }

  @override
  void dispose() {
    usernameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RegisterPageFE(
      usernameController: usernameController,
      emailController: emailController,
      passwordController: passwordController,
      confirmPasswordController: confirmPasswordController,
      onRegisterPressed: register,
      onLoginPressed: navigateToLogin,
      isPasswordVisible: _isPasswordVisible,
      onTogglePassword: togglePasswordVisibility,
      isConfirmPasswordVisible: _isConfirmPasswordVisible,
      onToggleConfirmPassword: toggleConfirmPasswordVisibility,
      isLoading: _isRegistering,
    );
  }
}
