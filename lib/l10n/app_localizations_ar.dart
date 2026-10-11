// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'فتنس لاند';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navWorkouts => 'التمارين';

  @override
  String get navMembership => 'العضوية';

  @override
  String get navProgress => 'التقدم';

  @override
  String get navProfile => 'الملف الشخصي';

  @override
  String get placeholderTitle => 'قريبًا';

  @override
  String get placeholderBody =>
      'هذا القسم لم يُبنَ بعد، وسيُضاف في مرحلة لاحقة.';

  @override
  String get logoPlaceholderNotice => 'مكان مؤقت للشعار';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get settingsLanguage => 'اللغة';

  @override
  String get settingsTheme => 'المظهر';

  @override
  String get themeSystem => 'النظام';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'داكن';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get settingsNote =>
      'هذه التفضيلات تنطبق على هذه الجلسة فقط. سيُضاف حفظها بين مرات التشغيل في مرحلة تطبيق الأعضاء.';
}
