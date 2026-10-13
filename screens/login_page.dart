import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'home_page.dart';
import 'register_page.dart';
import 'front-end/login_pageFE.dart';
import 'forgot_password_page.dart';
import '../theme/app_theme.dart';

class LoginPage extends StatefulWidget {
  final String? successMessage;

  const LoginPage({super.key, this.successMessage});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool _isLoggingIn = false;

  @override
  void initState() {
    super.initState();
    final successMessage = widget.successMessage;
    if (successMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMessage)),
        );
      });
    }
  }

  Future<String?> _resolveLoginEmail(String identifier) async {
    if (identifier.contains('@')) {
      return identifier;
    }

    final normalized = identifier.toLowerCase();

    final exactQuery = await FirebaseFirestore.instance
        .collection('users')
        .where('username', isEqualTo: identifier)
        .limit(1)
        .get();

    if (exactQuery.docs.isNotEmpty) {
      final data = exactQuery.docs.first.data();
      final email = data['email'] as String?;
      if (email != null && email.trim().isNotEmpty) {
        return email.trim();
      }
    }

    final lowerQuery = await FirebaseFirestore.instance
        .collection('users')
        .where('usernameLower', isEqualTo: normalized)
        .limit(1)
        .get();

    if (lowerQuery.docs.isEmpty) {
      return null;
    }

    final data = lowerQuery.docs.first.data();
    final email = data['email'] as String?;
    if (email == null || email.trim().isEmpty) {
      return null;
    }

    return email.trim();
  }

  Future<void> login() async {
    if (_isLoggingIn) return;

    final identifier = emailController.text.trim();
    final password = passwordController.text;

    if (identifier.isEmpty || password.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please enter email/username and password.')),
      );
      return;
    }

    final connectivityResult = await Connectivity().checkConnectivity();
    final isOnline = connectivityResult.any(
      (result) =>
          result == ConnectivityResult.wifi ||
          result == ConnectivityResult.mobile ||
          result == ConnectivityResult.ethernet,
    );

    if (!isOnline) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Connect to the internet first.')),
      );
      return;
    }

    setState(() {
      _isLoggingIn = true;
    });

    try {
      final loginEmail = await _resolveLoginEmail(identifier);
      if (loginEmail == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Incorrect username or password')),
        );
        return;
      }

      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: loginEmail,
        password: password,
      );

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomePage()),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      final message = switch (e.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' =>
          'Incorrect email/username or password.',
        'user-disabled' => 'This account has been disabled.',
        'invalid-email' => 'Enter a valid email address.',
        'network-request-failed' =>
          'Network error. Check your connection and try again.',
        'operation-not-allowed' =>
          'Email/password login is not enabled in Firebase.',
        _ => 'Unable to sign in. Please try again.',
      };

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;

      final message = switch (e.code) {
        'permission-denied' => 'Username lookup is blocked by Firestore rules.',
        'unavailable' ||
        'network-request-failed' =>
          'Network error. Check your connection and try again.',
        'failed-precondition' =>
          'Firebase is not ready for this operation. Check its configuration.',
        _ => 'Unable to look up that account. Please try again.',
      };

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to sign in. Please try again.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoggingIn = false;
        });
      }
    }
  }

  void navigateToSignUp() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RegisterPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.lightTheme,
      child: LoginPageFE(
        emailController: emailController,
        passwordController: passwordController,
        onLoginPressed: login,
        onSignUpPressed: navigateToSignUp,
        isLoading: _isLoggingIn,
        onForgotPasswordPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const ForgotPasswordPage(),
            ),
          );
        },
      ),
    );
  }
}
