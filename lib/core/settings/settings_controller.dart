import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// User-selectable app preferences.
///
/// A null [locale] means "follow the device language".
/// Persistence between launches is added in a later phase.
@immutable
class AppSettings {
  const AppSettings({this.themeMode = ThemeMode.system, this.locale});

  final ThemeMode themeMode;
  final Locale? locale;
}

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => const AppSettings();

  void setThemeMode(ThemeMode mode) {
    state = AppSettings(themeMode: mode, locale: state.locale);
  }

  void setLocale(Locale locale) {
    state = AppSettings(themeMode: state.themeMode, locale: locale);
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);
