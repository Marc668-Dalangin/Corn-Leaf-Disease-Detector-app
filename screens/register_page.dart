import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'front-end/register_pageFE.dart';
import 'login_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final addressController = TextEditingController();
  bool _isRegistering = false;
  String? _googleEmail;
  AuthCredential? _googleCredential;

  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

  String? _validateUsername(String username) {
    if (username.trim().isEmpty) {
      return 'Username is required.';
    }
    return null;
  }

  String? _validatePassword(String password) {
    if (password.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  Future<void> selectGoogleAccount() async {
    if (_isRegistering) return;

    final GoogleSignIn googleSignIn = GoogleSignIn();
    setState(() {
      _isRegistering = true;
    });

    try {
      await googleSignIn.signOut();
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        return;
      }

      final email = googleUser.email;
      final existingProfile = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      final existingSignInMethods = await FirebaseAuth.instance
          // ignore: deprecated_member_use
          .fetchSignInMethodsForEmail(email);
      if (existingProfile.docs.isNotEmpty || existingSignInMethods.isNotEmpty) {
        await googleSignIn.signOut();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This Google account is already registered. Please log in instead.',
            ),
          ),
        );
        return;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      if (!mounted) return;
      setState(() {
        _googleEmail = googleUser.email;
        _googleCredential = credential;
      });
    } on PlatformException catch (e) {
      // ignore: avoid_print
      print(
        'GOOGLE SIGN IN ERROR CODE: ${e.code}, MESSAGE: ${e.message}',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sign in failed (${e.code}): ${e.message ?? 'No additional details'}',
          ),
        ),
      );
    } on FirebaseAuthException catch (e) {
      // ignore: avoid_print
      print(
        'GOOGLE SIGN IN ERROR CODE: ${e.code}, MESSAGE: ${e.message}',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sign in failed (${e.code}): ${e.message ?? 'No additional details'}',
          ),
        ),
      );
    } catch (e, stackTrace) {
      debugPrint('GOOGLE SIGN IN ERROR: $e');
      debugPrint('$stackTrace');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sign in failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isRegistering = false;
        });
      }
    }
  }

  Future<void> register() async {
    if (_isRegistering) return;

    final username = usernameController.text.trim();
    final address = addressController.text.trim();
    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;

    if (_googleEmail == null || _googleCredential == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Continue with Google to get started.')),
      );
      return;
    }

    final usernameError = _validateUsername(username);
    if (usernameError != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(usernameError)),
      );
      return;
    }

    if (address.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Address is required.')),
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
          await FirebaseAuth.instance.signInWithCredential(_googleCredential!);

      final user = userCredential.user;
      if (user == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registration Failed')),
        );
        return;
      }

      final hasPasswordProvider = user.providerData
          .any((provider) => provider.providerId == 'password');
      if (!hasPasswordProvider) {
        final passwordCredential = EmailAuthProvider.credential(
          email: _googleEmail!,
          password: password,
        );
        await user.linkWithCredential(passwordCredential);
      }

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'username': username,
        'usernameLower': username.toLowerCase(),
        'email': _googleEmail!,
        'address': address,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await FirebaseAuth.instance.signOut();
      await GoogleSignIn().signOut();

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const LoginPage(
            successMessage:
                'Registration successful! Please log in with your credentials.',
          ),
        ),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      // ignore: avoid_print
      print(
        'GOOGLE SIGN IN ERROR CODE: ${e.code}, MESSAGE: ${e.message}',
      );
      if (!mounted) return;

      final friendly = switch (e.code) {
        'email-already-in-use' =>
          'This Google email already has a password account. Please log in.',
        'account-exists-with-different-credential' =>
          'This email is registered with another sign-in method. Please log in.',
        'provider-already-linked' =>
          'This account already has a password. Please log in with it.',
        'invalid-email' => 'Enter a valid email address.',
        'weak-password' => 'Choose a stronger password.',
        'credential-already-in-use' =>
          'This password is already linked to another account.',
        'network-request-failed' =>
          'Network error. Check your connection and try again.',
        _ => 'Unable to create your account. Please try again.',
      };

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$friendly (code: ${e.code}; ${e.message ?? 'No additional details'})',
          ),
        ),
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
    passwordController.dispose();
    confirmPasswordController.dispose();
    addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RegisterPageFE(
      usernameController: usernameController,
      passwordController: passwordController,
      confirmPasswordController: confirmPasswordController,
      addressController: addressController,
      googleEmail: _googleEmail,
      onGoogleSignInPressed: selectGoogleAccount,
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
