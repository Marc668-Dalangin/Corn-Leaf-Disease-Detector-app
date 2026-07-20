import 'package:shared_preferences/shared_preferences.dart';

class ConsentService {
  ConsentService._();

  static final ConsentService instance = ConsentService._();

  static const String _consentAcceptedKey = 'legal_consent_accepted';

  Future<bool> hasAcceptedConsent() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_consentAcceptedKey) ?? false;
  }

  Future<void> saveConsent() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_consentAcceptedKey, true);
  }
}
