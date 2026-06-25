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
                    child: Icon(
                      Icons.eco,
                      color: const Color(0xFF1E9B31),
                      size: 86 * uiScale,
                    ),
                  ),
                  SizedBox(height: 25 * uiScale),
                  Text(
                    'Reset Password',
                    style: TextStyle(
                      fontSize: 26 * uiScale,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                      letterSpacing: -0.5,
                    ),
                  ),
                  SizedBox(height: 8 * uiScale),
                  Text(
                    'Enter your new password',
                    style: TextStyle(
                      fontSize: 15 * uiScale,
                      fontWeight: FontWeight.w800,
                      color: Colors.black,
                    ),
                  ),
                  SizedBox(height: 35 * uiScale),
                  _buildLabeledTextField(
                    labelText: 'New Password',
                    controller: widget.newPasswordController,
                    hintText: 'Enter your new password',
                    icon: Icons.lock_outline,
                    obscureText: !widget.isPasswordVisible,
                    uiScale: uiScale,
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
                  SizedBox(height: 20 * uiScale),
                  _buildLabeledTextField(
                    labelText: 'Confirm Password',
                    controller: widget.confirmPasswordController,
                    hintText: 'Confirm your new password',
                    icon: Icons.lock_outline,
                    obscureText: !widget.isConfirmPasswordVisible,
                    uiScale: uiScale,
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
                  SizedBox(height: 35 * uiScale),
                  SizedBox(
                    width: double.infinity,
                    height: (55 * uiScale).clamp(48.0, 55.0).toDouble(),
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
                      child: Text(
                        'Reset Password',
                        style: TextStyle(
                          fontSize: 18 * uiScale,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 35 * uiScale),
                ],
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
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14 * uiScale),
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
