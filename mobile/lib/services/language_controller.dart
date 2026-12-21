import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageController extends ChangeNotifier {
  static const _storageKey = 'app_language_code';
  Locale? _locale;
  bool _initialized = false;

  Locale? get locale => _locale;
  bool get initialized => _initialized;
  bool get isBangla => _locale?.languageCode == 'bn';

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    final savedCode = preferences.getString(_storageKey);
    _locale = Locale(savedCode ?? 'en');
    if (savedCode == null) await preferences.setString(_storageKey, 'en');
    _initialized = true;
    notifyListeners();
  }

  Future<void> setLanguage(String languageCode) async {
    if (languageCode != 'en' && languageCode != 'bn') {
      throw ArgumentError.value(languageCode, 'languageCode');
    }
    _locale = Locale(languageCode);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_storageKey, languageCode);
    notifyListeners();
  }
}

final LanguageController languageController = LanguageController();
