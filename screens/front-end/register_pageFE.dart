import 'package:flutter/material.dart';
import 'package:sign_in_button/sign_in_button.dart';
import '../../widgets/app_loading_overlay.dart';

class RegisterPageFE extends StatefulWidget {
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final TextEditingController addressController;
  final String? googleEmail;
  final VoidCallback onGoogleSignInPressed;
  final VoidCallback onRegisterPressed;
  final VoidCallback onLoginPressed;

  final bool isPasswordVisible;
  final VoidCallback onTogglePassword;
  final bool isConfirmPasswordVisible;
  final VoidCallback onToggleConfirmPassword;
  final bool isLoading;

  const RegisterPageFE({
    super.key,
    required this.usernameController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.addressController,
    required this.googleEmail,
    required this.onGoogleSignInPressed,
    required this.onRegisterPressed,
    required this.onLoginPressed,
    required this.isPasswordVisible,
    required this.onTogglePassword,
    required this.isConfirmPasswordVisible,
    required this.onToggleConfirmPassword,
    this.isLoading = false,
  });

  @override
  State<RegisterPageFE> createState() => _RegisterPageFEState();
}

class _RegisterPageFEState extends State<RegisterPageFE> {
  double _uiScale(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;

    if (!isTablet) return 1.0;
    return isLandscape ? 0.88 : 0.92;
  }

  ({String label, Color color, double level}) _passwordStrength(String value) {
    if (value.isEmpty) {
      return (label: 'Poor', color: const Color(0xFFE53935), level: 0.0);
    }

    var score = 0;
    if (value.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(value)) score++;
    if (RegExp(r'\d').hasMatch(value)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(value)) score++;

    if (score <= 1) {
      return (label: 'Poor', color: const Color(0xFFE53935), level: 0.33);
    }
    if (score <= 3) {
      return (label: 'Strong', color: const Color(0xFFFB8C00), level: 0.66);
    }
    return (label: 'Very Strong', color: const Color(0xFF2E7D32), level: 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;
    final uiScale = _uiScale(context);
    final contentMaxWidth = isTablet ? (isLandscape ? 700.0 : 620.0) : 560.0;
    final horizontalPadding = isTablet ? (isLandscape ? 20.0 : 24.0) : 30.0;

    final lightTheme = Theme.of(context).copyWith(
      brightness: Brightness.light,
      scaffoldBackgroundColor: Colors.white,
      colorScheme: Theme.of(context).colorScheme.copyWith(
            brightness: Brightness.light,
            surface: Colors.white,
            onSurface: Colors.black,
          ),
      textTheme: Theme.of(context).textTheme.apply(
            bodyColor: Colors.black,
            displayColor: Colors.black,
          ),
    );

    return Theme(
      data: lightTheme,
      child: AppLoadingOverlay(
        isLoading: widget.isLoading,
        message: widget.googleEmail == null
            ? 'Connecting to Google...'
            : 'Creating your account...',
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: const Color(0xFF2F7F39),
            elevation: 0,
            centerTitle: true,
            title: const Text(
              "",
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: widget.onLoginPressed,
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
                      SizedBox(height: 30 * uiScale),
                      Container(
                        width: 100 * uiScale,
                        height: 100 * uiScale,
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFF1E9B31).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Icon(
                          Icons.eco,
                          color: const Color(0xFF1E9B31),
                          size: 70 * uiScale,
                        ),
                      ),
                      SizedBox(height: 20 * uiScale),
                      Text(
                        "Create Account",
                        style: TextStyle(
                          fontSize: 28 * uiScale,
                          fontWeight: FontWeight.w900,
                          color: Colors.black,
                          letterSpacing: -0.5,
                        ),
                      ),
                      SizedBox(height: 8 * uiScale),
                      Text(
                        widget.googleEmail == null
                            ? "Continue with Google to get started"
                            : "Complete your profile",
                        style: TextStyle(
                          fontSize: 15 * uiScale,
                          fontWeight: FontWeight.w800,
                          color: Colors.black,
                        ),
                      ),
                      SizedBox(height: 35 * uiScale),
                      if (widget.googleEmail == null) ...[
                        SizedBox(
                          width: double.infinity,
                          height: (56 * uiScale).clamp(50.0, 56.0).toDouble(),
                          child: SignInButton(
                            Buttons.google,
                            text: 'Continue with Google',
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(color: Colors.grey.shade400),
                            ),
                            onPressed: widget.isLoading
                                ? () {}
                                : widget.onGoogleSignInPressed,
                          ),
                        ),
                      ] else ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F7F2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFB8D8BC),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Signing up as',
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 12 * uiScale,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.googleEmail!,
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 15 * uiScale,
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 20 * uiScale),
                        _buildLabeledTextField(
                          labelText: "Username",
                          controller: widget.usernameController,
                          hintText: "Enter your Username",
                          icon: Icons.person_outline,
                          uiScale: uiScale,
                        ),
                        SizedBox(height: 20 * uiScale),
                        _buildLabeledTextField(
                          labelText: "Address",
                          controller: widget.addressController,
                          hintText: "Enter your address",
                          icon: Icons.location_on_outlined,
                          uiScale: uiScale,
                        ),
                        SizedBox(height: 20 * uiScale),
                        _buildLabeledTextField(
                          labelText: "Password",
                          controller: widget.passwordController,
                          hintText: "At least 6 characters",
                          icon: Icons.lock_outline,
                          isPasswordField: true,
                          isVisible: widget.isPasswordVisible,
                          onToggleVisibility: widget.onTogglePassword,
                          uiScale: uiScale,
                        ),
                        SizedBox(height: 8 * uiScale),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: widget.passwordController,
                          builder: (context, value, _) {
                            final strength = _passwordStrength(value.text);
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: LinearProgressIndicator(
                                    value: strength.level,
                                    minHeight: 8,
                                    backgroundColor: const Color(0xFFE0E0E0),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      strength.color,
                                    ),
                                  ),
                                ),
                                SizedBox(height: 6 * uiScale),
                                Text(
                                  'Password Strength: ${strength.label}',
                                  style: TextStyle(
                                    fontSize: 12 * uiScale,
                                    fontWeight: FontWeight.w800,
                                    color: strength.color,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        SizedBox(height: 20 * uiScale),
                        _buildLabeledTextField(
                          labelText: "Confirm Password",
                          controller: widget.confirmPasswordController,
                          hintText: "Re-enter your password",
                          icon: Icons.lock_outline,
                          isPasswordField: true,
                          isVisible: widget.isConfirmPasswordVisible,
                          onToggleVisibility: widget.onToggleConfirmPassword,
                          uiScale: uiScale,
                        ),
                        SizedBox(height: 35 * uiScale),
                        SizedBox(
                          width: double.infinity,
                          height: (55 * uiScale).clamp(48.0, 55.0).toDouble(),
                          child: ElevatedButton(
                            onPressed: widget.isLoading
                                ? null
                                : widget.onRegisterPressed,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2F7F39),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              elevation: 5,
                              shadowColor: Colors.black45,
                            ),
                            child: Text(
                              "Create Account",
                              style: TextStyle(
                                fontSize: 18 * uiScale,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                      SizedBox(height: 35 * uiScale),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "Already have an account?  ",
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.bold,
                              fontSize: 14 * uiScale,
                            ),
                          ),
                          GestureDetector(
                            onTap: widget.onLoginPressed,
                            child: Text(
                              "Login >",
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
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required double uiScale,
    bool isPasswordField = false,
    bool isVisible = false,
    VoidCallback? onToggleVisibility,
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
        obscureText: isPasswordField && !isVisible,
        cursorColor: const Color(0xFF2F7F39),
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: Colors.black,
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
          suffixIcon: isPasswordField
              ? IconButton(
                  icon: Icon(
                    isVisible ? Icons.visibility : Icons.visibility_off,
                    color: Colors.grey.shade500,
                  ),
                  onPressed: onToggleVisibility,
                )
              : null,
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
    required double uiScale,
    bool isPasswordField = false,
    bool isVisible = false,
    VoidCallback? onToggleVisibility,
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
          uiScale: uiScale,
          isPasswordField: isPasswordField,
          isVisible: isVisible,
          onToggleVisibility: onToggleVisibility,
        ),
      ],
    );
  }
}
