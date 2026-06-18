import 'package:flutter/material.dart';

class ResetPasswordPageFE extends StatefulWidget {
  final VoidCallback onResetPressed;
  final VoidCallback onBackToLoginPressed;

  final TextEditingController newPasswordController;
  final TextEditingController confirmPasswordController;

  final bool isPasswordVisible;
  final VoidCallback onTogglePassword;

  final bool isConfirmPasswordVisible;
  final VoidCallback onToggleConfirmPassword;

  const ResetPasswordPageFE({
    super.key,
    required this.newPasswordController,
    required this.confirmPasswordController,
    required this.onResetPressed,
    required this.onBackToLoginPressed,
    required this.isPasswordVisible,
    required this.onTogglePassword,
    required this.isConfirmPasswordVisible,
    required this.onToggleConfirmPassword,
  });

  @override
  State<ResetPasswordPageFE> createState() => _ResetPasswordPageFEState();
}

class _ResetPasswordPageFEState extends State<ResetPasswordPageFE> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF2F7F39),
        elevation: 0,
        centerTitle: true,
        title: const Text(
          '',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: widget.onBackToLoginPressed,
        ),
      ),
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 35.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E9B31).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(
                  Icons.eco,
                  color: Color(0xFF1E9B31),
                  size: 86,
                ),
              ),
              const SizedBox(height: 25),
              const Text(
                'Reset Password',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Enter your new password',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Colors.black,
                ),
              ),
              const SizedBox(height: 35),
              _buildLabeledTextField(
                labelText: 'New Password',
                controller: widget.newPasswordController,
                hintText: 'Enter your new password',
                icon: Icons.lock_outline,
                obscureText: !widget.isPasswordVisible,
                suffixIcon: IconButton(
                  onPressed: widget.onTogglePassword,
                  icon: Icon(
                    widget.isPasswordVisible
                        ? Icons.visibility
                        : Icons.visibility_off,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _buildLabeledTextField(
                labelText: 'Confirm Password',
                controller: widget.confirmPasswordController,
                hintText: 'Confirm your new password',
                icon: Icons.lock_outline,
                obscureText: !widget.isConfirmPasswordVisible,
                suffixIcon: IconButton(
                  onPressed: widget.onToggleConfirmPassword,
                  icon: Icon(
                    widget.isConfirmPasswordVisible
                        ? Icons.visibility
                        : Icons.visibility_off,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              const SizedBox(height: 35),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: widget.onResetPressed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2F7F39),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    elevation: 5,
                    shadowColor: Colors.black45,
                  ),
                  child: const Text(
                    'Reset Password',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 35),
            ],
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
    Widget? suffixIcon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.4),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        style: const TextStyle(fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: Colors.grey.shade500,
            fontWeight: FontWeight.bold,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15.0),
            child: Icon(icon, color: Colors.grey.shade600, size: 28),
          ),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 20),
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
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 6),
        _buildTextField(
          controller: controller,
          hintText: hintText,
          icon: icon,
          obscureText: obscureText,
          suffixIcon: suffixIcon,
        ),
      ],
    );
  }
}
