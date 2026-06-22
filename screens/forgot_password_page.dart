import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'front-end/forgot_password_pageFE.dart';
import 'login_page.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final emailController = TextEditingController();


  String? _lastSentEmail;

  @override
  void dispose() {
    emailController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp(String email) async {
    if (email.isEmpty) {
      throw Exception('Email is required.');
    }

    await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());

    _lastSentEmail = email.trim();
  }

  String? _lastOtp;

  String _generateOtp() {
    final now = DateTime.now().millisecondsSinceEpoch;
    // Deterministic-ish for demo purposes; replace with secure RNG in production.
    final seed = now % 1000000;
    return seed.toString().padLeft(6, '0');
  }

  Future<void> _onCheckConfirmation() async {
    if (_lastSentEmail == null || _lastSentEmail!.isEmpty) {
      throw Exception('Please send confirmation first.');
    }
  }

  void _backToLogin() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ForgotPasswordPageFE(
      emailController: emailController,
      onBackToLogin: _backToLogin,
      onSendOtp: _sendOtp,
      onCheckConfirmation: _onCheckConfirmation,
      onContinueToResetPassword: () {
        // After successful confirmation step, navigate back to login.
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginPage()),
        );
      },
    );
  }
}
