import 'package:flutter/material.dart';
import '../../widgets/app_loading_overlay.dart';

class ForgotPasswordPageFE extends StatefulWidget {
  final TextEditingController emailController;
  final VoidCallback onBackToLogin;

  final Future<void> Function(String email) onSendOtp;

  /// Called when the user taps "Confirm" after checking their email.
  final Future<void> Function() onCheckConfirmation;

  final VoidCallback onContinueToResetPassword;

  const ForgotPasswordPageFE({
    super.key,
    required this.emailController,
    required this.onBackToLogin,
    required this.onSendOtp,
    required this.onCheckConfirmation,
    required this.onContinueToResetPassword,
  });

  @override
  State<ForgotPasswordPageFE> createState() => _ForgotPasswordPageFEState();
}

class _ForgotPasswordPageFEState extends State<ForgotPasswordPageFE> {
  bool _isSending = false;

  final bool _showSuccess = false;

  void _goBackToLogin() {
    widget.onBackToLogin();
  }

  bool _confirmationStep = false;
  bool _isVerifying = false;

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
        isLoading: _isSending || _isVerifying,
        message: _isSending ? 'Sending confirmation email...' : 'Verifying...',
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
              onPressed: _goBackToLogin,
            ),
          ),
          body: _showSuccess
              ? _buildSuccessView()
              : SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: horizontalPadding),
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
                                color:
                                    const Color(0xFF1E9B31).withOpacity(0.15),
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
                              "Forgot Password",
                              style: TextStyle(
                                fontSize: 26 * uiScale,
                                fontWeight: FontWeight.w900,
                                color: Colors.black,
                                letterSpacing: -0.5,
                              ),
                            ),
                            SizedBox(height: 8 * uiScale),
                            Text(
                              _confirmationStep
                                  ? 'Check your email and confirm to continue'
                                  : 'Enter your registered email to receive a confirmation email',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14 * uiScale,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF828282),
                              ),
                            ),
                            SizedBox(height: 35 * uiScale),
                            if (!_confirmationStep) ...[
                              _buildLabeledTextField(
                                labelText: 'Email',
                                controller: widget.emailController,
                                hintText: 'Enter your Email',
                                icon: Icons.mail_outline,
                                obscureText: false,
                                uiScale: uiScale,
                              ),
                              SizedBox(height: 20 * uiScale),
                              SizedBox(
                                width: double.infinity,
                                height:
                                    (55 * uiScale).clamp(48.0, 55.0).toDouble(),
                                child: ElevatedButton(
                                  onPressed: _isSending
                                      ? null
                                      : () async {
                                          final email = widget
                                              .emailController.text
                                              .trim();
                                          setState(() => _isSending = true);
                                          try {
                                            await widget.onSendOtp(email);
                                            if (!mounted) return;
                                            setState(() {
                                              _isSending = false;
                                              _confirmationStep = true;
                                            });
                                          } catch (e) {
                                            if (!mounted) return;
                                            setState(() => _isSending = false);
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                  content: Text(e.toString())),
                                            );
                                          }
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2F7F39),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    elevation: 5,
                                    shadowColor: Colors.black45,
                                  ),
                                  child: Text(
                                    'Send Confirmation',
                                    style: TextStyle(
                                      fontSize: 18 * uiScale,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: 35 * uiScale),
                            ] else ...[
                              SizedBox(height: 20 * uiScale),
                              _buildSuccessMessageCard(uiScale: uiScale),
                              SizedBox(height: 20 * uiScale),
                              SizedBox(
                                width: double.infinity,
                                height:
                                    (55 * uiScale).clamp(48.0, 55.0).toDouble(),
                                child: ElevatedButton(
                                  onPressed: _isVerifying
                                      ? null
                                      : () async {
                                          setState(() => _isVerifying = true);
                                          try {
                                            await widget.onCheckConfirmation();
                                            if (!mounted) return;
                                            widget.onContinueToResetPassword();
                                          } catch (e) {
                                            if (!mounted) return;
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                  content: Text(e.toString())),
                                            );
                                          } finally {
                                            if (mounted) {
                                              setState(
                                                  () => _isVerifying = false);
                                            }
                                          }
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2F7F39),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    elevation: 5,
                                    shadowColor: Colors.black45,
                                  ),
                                  child: Text(
                                    'Confirm',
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

  Widget _buildSuccessMessageCard({required double uiScale}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF2F7F39).withOpacity(0.15),
        borderRadius: BorderRadius.circular(15),
      ),
      padding: EdgeInsets.all(16 * uiScale),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Confirmation Sent',
            style: TextStyle(
              fontSize: 16 * uiScale,
              fontWeight: FontWeight.w800,
              color: Colors.black,
            ),
          ),
          SizedBox(height: 8 * uiScale),
          Text(
            'Check your inbox and open the confirmation email to continue.',
            style: TextStyle(
              fontSize: 13 * uiScale,
              fontWeight: FontWeight.w600,
              color: Color(0xFF828282),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaitingConfirmationCard({required double uiScale}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF2F7F39).withOpacity(0.15),
        borderRadius: BorderRadius.circular(15),
      ),
      padding: EdgeInsets.all(16 * uiScale),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Waiting for confirmation',
            style: TextStyle(
              fontSize: 16 * uiScale,
              fontWeight: FontWeight.w800,
              color: Colors.black,
            ),
          ),
          SizedBox(height: 8 * uiScale),
          Text(
            'Please check your email and click the confirmation link. Then press Confirm to continue.',
            style: TextStyle(
              fontSize: 13 * uiScale,
              fontWeight: FontWeight.w600,
              color: Color(0xFF828282),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required bool obscureText,
    required double uiScale,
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
            fontSize: 13.5 * uiScale,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15.0),
            child: Icon(icon, color: Colors.grey.shade600, size: 28 * uiScale),
          ),
          border: InputBorder.none,
          contentPadding:
              EdgeInsets.symmetric(vertical: (20 * uiScale).clamp(16.0, 20.0)),
        ),
      ),
    );
  }

  Widget _buildSuccessView() {
    return const SizedBox.shrink();
  }

  Widget _buildLabeledTextField({
    required String labelText,
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required bool obscureText,
    required double uiScale,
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
        ),
      ],
    );
  }
}
