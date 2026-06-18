import 'package:flutter/material.dart';

// This file documents the OTP email mismatch reality.
// FirebaseAuth email password reset does not provide a 6-digit OTP
// that you can inject/verify client-side. If you need an OTP that
// appears in the email, you must implement it yourself with a backend
// (Cloud Functions) and verify the OTP server-side.
class ForgotPasswordControllerDocs extends StatelessWidget {
  const ForgotPasswordControllerDocs({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
