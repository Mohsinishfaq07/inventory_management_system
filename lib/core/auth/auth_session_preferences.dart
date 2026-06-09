import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores the "Keep me logged in" choice. Firebase Auth already persists sessions
/// on mobile; when this is false we sign the user out on next app launch so they
/// must enter credentials again.
class AuthSessionPreferences {
  AuthSessionPreferences._();

  static const String _keyKeepLoggedIn = 'auth_keep_logged_in';

  /// Defaults to true so existing installs keep current behavior until the user changes it.
  static Future<bool> getKeepLoggedIn() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyKeepLoggedIn) ?? true;
  }

  static Future<void> setKeepLoggedIn(bool value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyKeepLoggedIn, value);
  }

  /// Call once on startup before routing by auth state. If the user opted out of
  /// staying logged in, clear the persisted Firebase session.
  static Future<void> applyKeepLoggedInOnStartup() async {
    final bool keep = await getKeepLoggedIn();
    if (!keep && FirebaseAuth.instance.currentUser != null) {
      await FirebaseAuth.instance.signOut();
    }
  }
}
