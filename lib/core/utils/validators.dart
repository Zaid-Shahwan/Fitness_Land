import '../../l10n/app_localizations.dart';

/// Form validators returning localized messages (null means valid).
abstract final class Validators {
  static final RegExp _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static const int minPasswordLength = 8;

  static String? notEmpty(AppLocalizations l10n, String? value) {
    if (value == null || value.trim().isEmpty) return l10n.validationRequired;
    return null;
  }

  static String? email(AppLocalizations l10n, String? value) {
    final empty = notEmpty(l10n, value);
    if (empty != null) return empty;
    return _email.hasMatch(value!.trim()) ? null : l10n.validationEmail;
  }

  static String? password(AppLocalizations l10n, String? value) {
    final empty = notEmpty(l10n, value);
    if (empty != null) return empty;
    return value!.length >= minPasswordLength
        ? null
        : l10n.validationPasswordShort;
  }

  static String? confirmPassword(
    AppLocalizations l10n,
    String? value,
    String original,
  ) {
    final empty = notEmpty(l10n, value);
    if (empty != null) return empty;
    return value == original ? null : l10n.validationPasswordMismatch;
  }
}
