import 'package:firebase_auth/firebase_auth.dart';

class GuestSessionService {
  GuestSessionService._();

  static final GuestSessionService instance = GuestSessionService._();

  bool _localGuestMode = false;

  bool get isGuest {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return _localGuestMode;
      if (user.isAnonymous) return true;
      _localGuestMode = false;
      return false;
    } catch (_) {
      return _localGuestMode;
    }
  }

  void enterGuestMode() {
    _localGuestMode = true;
  }

  void exitGuestMode() {
    _localGuestMode = false;
  }
}
