import 'package:flutter/material.dart';

class ForgotPasswordSuccessPageFE extends StatelessWidget {
  final VoidCallback onGoToLogin;

  const ForgotPasswordSuccessPageFE({
    super.key,
    required this.onGoToLogin,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;
    final uiScale = isTablet ? (isLandscape ? 0.88 : 0.92) : 1.0;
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
        automaticallyImplyLeading: false,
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
                  SizedBox(height: 60 * uiScale),
                  Container(
                    width: 130 * uiScale,
                    height: 130 * uiScale,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E9B31).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Icon(
                      Icons.check_circle,
                      color: const Color(0xFF1E9B31),
                      size: 92 * uiScale,
                    ),
                  ),
                  SizedBox(height: 25 * uiScale),
                  Text(
                    'Confirmation Sent',
                    style: TextStyle(
                      fontSize: 26 * uiScale,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                      letterSpacing: -0.5,
                    ),
                  ),
                  SizedBox(height: 10 * uiScale),
                  Text(
                    'We sent a confirmation message to your email.\nPlease open your inbox and follow the instructions.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14 * uiScale,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF828282),
                    ),
                  ),
                  SizedBox(height: 40 * uiScale),
                  SizedBox(
                    width: double.infinity,
                    height: (55 * uiScale).clamp(48.0, 55.0).toDouble(),
                    child: ElevatedButton(
                      onPressed: onGoToLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2F7F39),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                        elevation: 5,
                        shadowColor: Colors.black45,
                      ),
                      child: Text(
                        'Back to Login',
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
}
