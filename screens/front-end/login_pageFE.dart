import 'package:flutter/material.dart';
import '../../widgets/app_loading_overlay.dart';
import '../front_consent_screen.dart';

class LoginPageFE extends StatefulWidget {
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final VoidCallback onLoginPressed;
  final VoidCallback onSignUpPressed;
  final VoidCallback onForgotPasswordPressed;
  final bool isLoading;

  const LoginPageFE({
    super.key,
    required this.emailController,
    required this.passwordController,
    required this.onLoginPressed,
    required this.onSignUpPressed,
    required this.onForgotPasswordPressed,
    this.isLoading = false,
  });

  @override
  State<LoginPageFE> createState() => _LoginPageFEState();
}

class _LoginPageFEState extends State<LoginPageFE> {
  bool _obscurePassword = true;

  double _uiScale(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;

    if (!isTablet) return 1.0;
    return isLandscape ? 0.88 : 0.92;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;
    final uiScale = _uiScale(context);
    final contentMaxWidth = isTablet ? (isLandscape ? 700.0 : 620.0) : 560.0;
    final horizontalPadding = isTablet ? (isLandscape ? 20.0 : 24.0) : 30.0;

    return AppLoadingOverlay(
      isLoading: widget.isLoading,
      message: 'Signing in...',
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: const Color(0xFF2F8A3A),
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (!mounted) return;

              final navigator = Navigator.of(context);
              if (navigator.canPop()) {
                navigator.pop();
              } else {
                navigator.pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => const FrontConsentScreen(),
                  ),
                );
              }
            },
          ),
          title: const Text(
            "",
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: SingleChildScrollView(
          // THIS LINE REMOVES THE SCROLL STRETCHING EFFECT
          physics: const ClampingScrollPhysics(),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: contentMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(height: 40 * uiScale),
                    Container(
                      width: 130 * uiScale,
                      height: 130 * uiScale,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E9B31).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Image.asset(
                        'assets/logo/corn_leaf_logo.png',
                        width: 90 * uiScale,
                        height: 90 * uiScale,
                        fit: BoxFit.contain,
                      ),
                    ),
                    SizedBox(height: 25 * uiScale),
                    Text(
                      "Welcome Back",
                      style: TextStyle(
                        fontSize: 32 * uiScale,
                        fontWeight: FontWeight.w900,
                        color: Colors.black,
                        letterSpacing: -0.5,
                      ),
                    ),
                    SizedBox(height: 8 * uiScale),
                    Text(
                      "Login to Continue",
                      style: TextStyle(
                        fontSize: 15 * uiScale,
                        fontWeight: FontWeight.w800,
                        color: Colors.black,
                      ),
                    ),
                    SizedBox(height: 40 * uiScale),
                    _buildLabeledTextField(
                      labelText: "Email or Username",
                      controller: widget.emailController,
                      hintText: "Enter your Email or Username",
                      icon: Icons.mail_outline,
                      obscureText: false,
                      uiScale: uiScale,
                    ),
                    SizedBox(height: 20 * uiScale),
                    _buildLabeledTextField(
                      labelText: "Password",
                      controller: widget.passwordController,
                      hintText: "Enter your Password",
                      icon: Icons.lock_outline,
                      obscureText: _obscurePassword,
                      uiScale: uiScale,
                      suffixIcon: IconButton(
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: widget.isLoading
                            ? null
                            : widget.onForgotPasswordPressed,
                        child: Text(
                          'Forgot Password?',
                          style: TextStyle(
                            color: const Color(0xFF2F7F39),
                            fontWeight: FontWeight.w700,
                            fontSize: 13 * uiScale,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 10 * uiScale),
                    SizedBox(
                      width: double.infinity,
                      height: (55 * uiScale).clamp(48.0, 55.0).toDouble(),
                      child: ElevatedButton(
                        onPressed:
                            widget.isLoading ? null : widget.onLoginPressed,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2F7F39),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                          elevation: 5,
                          shadowColor: Colors.black45,
                        ),
                        child: Text(
                          "Login",
                          style: TextStyle(
                            fontSize: 18 * uiScale,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 35 * uiScale),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Divider(
                            color: Colors.grey.shade500,
                            thickness: 2,
                            endIndent: 15,
                            indent: 15,
                          ),
                        ),
                        Text(
                          "OR",
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.bold,
                            fontSize: 14 * uiScale,
                          ),
                        ),
                        Expanded(
                          child: Divider(
                            color: Colors.grey.shade500,
                            thickness: 2,
                            indent: 15,
                            endIndent: 15,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 25 * uiScale),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Don't have an account?  ",
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.bold,
                            fontSize: 14 * uiScale,
                          ),
                        ),
                        GestureDetector(
                          onTap:
                              widget.isLoading ? null : widget.onSignUpPressed,
                          child: Text(
                            "Sign Up >",
                            style: TextStyle(
                              color: const Color(0xFF2F7F39),
                              fontWeight: FontWeight.bold,
                              fontSize: 14 * uiScale,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 40 * uiScale),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required bool obscureText,
    required double uiScale,
    Widget? suffixIcon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.black,
          width: 1,
        ),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14 * uiScale,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: Colors.grey.shade500,
            fontWeight: FontWeight.bold,
            fontSize: 13.5 * uiScale,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15.0),
            child: Icon(icon, color: Colors.grey.shade600, size: 28 * uiScale),
          ),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          contentPadding:
              EdgeInsets.symmetric(vertical: (20 * uiScale).clamp(16.0, 20.0)),
        ),
      ),
    );
  }

  Widget _buildLabeledTextField({
    required String labelText,
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required bool obscureText,
    required double uiScale,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          labelText,
          style: TextStyle(
            color: Colors.grey.shade600,
            fontWeight: FontWeight.bold,
            fontSize: 14 * uiScale,
          ),
        ),
        SizedBox(height: 6 * uiScale),
        _buildTextField(
          controller: controller,
          hintText: hintText,
          icon: icon,
          obscureText: obscureText,
          uiScale: uiScale,
          suffixIcon: suffixIcon,
        ),
      ],
    );
  }
}
