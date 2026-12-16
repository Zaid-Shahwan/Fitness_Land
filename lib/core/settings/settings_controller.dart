import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final localSettingsProvider = Provider<SharedPreferences?>((ref) => null);

/// User-selectable app preferences.
///
/// A null [locale] means "follow the device language".
@immutable
class AppSettings {
  const AppSettings({this.themeMode = ThemeMode.system, this.locale});

  final ThemeMode themeMode;
  final Locale? locale;
}

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final prefs = ref.watch(localSettingsProvider);
    final mode = prefs?.getString('themeMode');
    final language = prefs?.getString('language');
    return AppSettings(
      themeMode:
          ThemeMode.values.where((v) => v.name == mode).firstOrNull ??
          ThemeMode.system,
      locale: ['en', 'ar'].contains(language) ? Locale(language!) : null,
    );
  }

  void setThemeMode(ThemeMode mode) {
    state = AppSettings(themeMode: mode, locale: state.locale);
    ref.read(localSettingsProvider)?.setString('themeMode', mode.name);
  }

  void setLocale(Locale locale) {
    state = AppSettings(themeMode: state.themeMode, locale: locale);
    ref.read(localSettingsProvider)?.setString('language', locale.languageCode);
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);
