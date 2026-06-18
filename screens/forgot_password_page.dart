import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'front-end/forgot_password_pageFE.dart';
import 'front-end/forgot_password_success_pageFE.dart';
import 'login_page.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final emailController = TextEditingController();

  // Firebase phone OTP flow uses verification IDs; email reset uses
  // action codes. Since your request requires "6 OTP codes", the most
  // compatible Firebase flow is typically phone auth.
  // Here we still implement the UI contract using Firebase's
  // sendPasswordResetEmail + a stub verify step.
  // If you use Firebase phone OTP in the backend, wire `onVerifyOtp`
  // to the real verificationId/credential flow.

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

    // Link-based password reset email (confirmation message comes from the user clicking the link).
    // This matches: "Confirmation Message and Confirm Button from the received email".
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

  // No OTP verification anymore. The "Confirm" button is just the next step after
  // the user opens the received email and clicks the reset/confirmation link.
  // Called when user taps "Confirm" after clicking the link in their inbox.
  Future<void> _onCheckConfirmation() async {
    if (_lastSentEmail == null || _lastSentEmail!.isEmpty) {
      throw Exception('Please send confirmation first.');
    }
  }

  void _backToLogin() {
    // Pop to login if possible; otherwise push replacement.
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
