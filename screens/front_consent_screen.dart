import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/legal/consent_service.dart';
import '../features/legal/privacy_notice_page.dart';
import 'login_page.dart';
import 'welcome_choice_page.dart';

class FrontConsentScreen extends StatefulWidget {
  const FrontConsentScreen({super.key});

  @override
  State<FrontConsentScreen> createState() => _FrontConsentScreenState();
}

class _FrontConsentScreenState extends State<FrontConsentScreen> {
  static const _consentPreferenceKey = 'has_accepted_consent';

  bool _isConsentAgreed = false;
  bool _isConsentLocked = false;
  bool _isContinuing = false;

  @override
  void initState() {
    super.initState();
    _loadConsent();
  }

  Future<void> _loadConsent() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || prefs.getBool(_consentPreferenceKey) != true) return;

    setState(() {
      _isConsentAgreed = true;
      _isConsentLocked = true;
    });
  }

  Future<void> _continue({required bool asGuest}) async {
    if (!_isConsentAgreed || _isContinuing) return;

    setState(() {
      _isContinuing = true;
      _isConsentLocked = true;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_consentPreferenceKey, true);
    await ConsentService.instance.saveConsent();
    if (!mounted) return;

    if (asGuest) {
      WelcomeChoicePage.continueAsGuest(context);
      return;
    }

    setState(() {
      _isContinuing = false;
    });
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2F7F39);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Icon(
                    Icons.agriculture_rounded,
                    size: 64,
                    color: Colors.green[700],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Corn Leaf Health Diagnostic',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Arial',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF202820),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Instant field AI analysis for leaf disease identification and crop health management.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Colors.grey[700],
                    ),
                  ),
                  const SizedBox(height: 28),
                  const _FeatureTile(
                    icon: Icons.center_focus_strong,
                    title: 'Instant Leaf Analysis',
                  ),
                  const SizedBox(height: 10),
                  const _FeatureTile(
                    icon: Icons.healing_outlined,
                    title: 'Disease Management Advice',
                  ),
                  const SizedBox(height: 10),
                  const _FeatureTile(
                    icon: Icons.wifi_off_rounded,
                    title: 'Works Offline in the Field',
                  ),
                  const SizedBox(height: 22),
                  Material(
                    color: Colors.white,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      side: BorderSide(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: _isConsentAgreed,
                            activeColor: primaryColor,
                            onChanged: _isConsentLocked
                                ? null
                                : (value) => setState(
                                      () => _isConsentAgreed = value ?? false,
                                    ),
                            title: const Text(
                              'I have read and agree to the Privacy Notice and Terms of Use.',
                              style: TextStyle(fontSize: 14, height: 1.4),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const PrivacyNoticePage(),
                                  ),
                                );
                              },
                              child: const Text(
                                'Read Privacy Notice and Terms of Use',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _isConsentAgreed && !_isContinuing
                          ? () => _continue(asGuest: false)
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isContinuing
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Sign In'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      onPressed: _isConsentAgreed && !_isContinuing
                          ? () => _continue(asGuest: true)
                          : null,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: primaryColor,
                        side: const BorderSide(color: primaryColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text('Continue as Guest'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.green[700], size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
