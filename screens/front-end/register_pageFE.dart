import 'package:flutter/material.dart';
import '../../widgets/app_loading_overlay.dart';

class RegisterPageFE extends StatelessWidget {
  final TextEditingController usernameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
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
    required this.emailController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.onRegisterPressed,
    required this.onLoginPressed,
    required this.isPasswordVisible,
    required this.onTogglePassword,
    required this.isConfirmPasswordVisible,
    required this.onToggleConfirmPassword,
    this.isLoading = false,
  });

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
        isLoading: isLoading,
        message: 'Creating your account...',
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
              onPressed: onLoginPressed,
            ),
          ),
          body: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 35.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 30),

                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E9B31).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(
                      Icons.eco,
                      color: Color(0xFF1E9B31),
                      size: 70,
                    ),
                  ),
                  const SizedBox(height: 20),

                  const Text(
                    "Create Account",
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "Sign up to get started",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 35),

                  _buildLabeledTextField(
                    labelText: "Username",
                    controller: usernameController,
                    hintText: "Enter your Username",
                    icon: Icons.person_outline,
                  ),

                  const SizedBox(height: 20),

                  _buildLabeledTextField(
                    labelText: "Email",
                    controller: emailController,
                    hintText: "Enter your Gmail (example@gmail.com)",
                    icon: Icons.mail_outline,
                  ),
                  const SizedBox(height: 20),

                  _buildLabeledTextField(
                    labelText: "Password",
                    controller: passwordController,
                    hintText: "Enter your Password",
                    icon: Icons.lock_outline,
                    isPasswordField: true,
                    isVisible: isPasswordVisible,
                    onToggleVisibility: onTogglePassword,
                  ),
                  const SizedBox(height: 8),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: passwordController,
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
                          const SizedBox(height: 6),
                          Text(
                            'Password Strength: ${strength.label}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: strength.color,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),

                  _buildLabeledTextField(
                    labelText: "Confirm Password",
                    controller: confirmPasswordController,
                    hintText: "Enter your Confirm Password",
                    icon: Icons.lock_outline,
                    isPasswordField: true,
                    isVisible: isConfirmPasswordVisible,
                    onToggleVisibility: onToggleConfirmPassword,
                  ),
                  const SizedBox(height: 35),

                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: isLoading ? null : onRegisterPressed,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2F7F39),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                        elevation: 5,
                        shadowColor: Colors.black45,
                      ),
                      child: const Text(
                        "Register",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 35),

                  // OR Divider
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
                          fontSize: 14,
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
                  const SizedBox(height: 25),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Already have an account?  ",
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      GestureDetector(
                        onTap: onLoginPressed,
                        child: const Text(
                          "Login >",
                          style: TextStyle(
                            color: Color(0xFF2F7F39),
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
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
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: Colors.black,
        ),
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
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 6),
        _buildTextField(
          controller: controller,
          hintText: hintText,
          icon: icon,
          isPasswordField: isPasswordField,
          isVisible: isVisible,
          onToggleVisibility: onToggleVisibility,
        ),
      ],
    );
  }
}
