import 'package:shared_preferences/shared_preferences.dart';

class AppSettingsStorage {
  AppSettingsStorage._();

  static final AppSettingsStorage instance = AppSettingsStorage._();

  static const _keyTheme = 'theme_mode';
  static const _keyDailyReminder = 'remind_weekly';

  Future<String?> getThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyTheme);
  }

  Future<void> setThemeMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyTheme, mode);
  }

  Future<bool> getDailyReminder() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyDailyReminder) ?? true;
  }

  Future<void> setDailyReminder(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDailyReminder, value);
  }
}
