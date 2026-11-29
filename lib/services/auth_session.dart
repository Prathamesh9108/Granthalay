import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';

/// Persists librarian login state across app restarts.
class AuthSession {
  AuthSession._();

  static Future<bool> isLoggedIn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(AppConstants.keyIsLoggedIn) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> saveLogin(String username) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppConstants.keyIsLoggedIn, true);
      await prefs.setString(AppConstants.keyUsername, username);
    } catch (_) {}
  }

  static Future<void> clearSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppConstants.keyIsLoggedIn, false);
      await prefs.remove(AppConstants.keyUsername);
    } catch (_) {}
  }
}
