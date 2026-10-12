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

  @override
  String get signInTitle => 'أهلًا بعودتك';

  @override
  String get signInSubtitle => 'سجّل الدخول لمتابعة تمارينك وعضويتك.';

  @override
  String get signUpTitle => 'أنشئ حسابك';

  @override
  String get signUpSubtitle => 'انضم إلى فتنس لاند خلال دقيقة.';

  @override
  String get resetTitle => 'إعادة تعيين كلمة المرور';

  @override
  String get resetSubtitle =>
      'أدخل بريدك الإلكتروني وسنرسل لك رابطًا لإعادة التعيين.';

  @override
  String get emailLabel => 'البريد الإلكتروني';

  @override
  String get membershipNumberLabel => 'رقم العضوية';

  @override
  String get phoneNumberLabel => 'رقم الهاتف';

  @override
  String get initialPasswordHint => 'كلمة المرور الأولية هي رقم عضويتك.';

  @override
  String get sendVerificationCodeButton => 'إرسال رمز التحقق';

  @override
  String get passwordLabel => 'كلمة المرور';

  @override
  String get confirmPasswordLabel => 'تأكيد كلمة المرور';

  @override
  String get nameLabel => 'الاسم الكامل';

  @override
  String get signInButton => 'تسجيل الدخول';

  @override
  String get signUpButton => 'إنشاء حساب';

  @override
  String get resetSendButton => 'إرسال رابط إعادة التعيين';

  @override
  String get forgotPasswordLink => 'نسيت كلمة المرور؟';

  @override
  String get noAccountPrompt => 'جديد في فتنس لاند؟';

  @override
  String get haveAccountPrompt => 'لديك حساب بالفعل؟';

  @override
  String get backToSignIn => 'العودة إلى تسجيل الدخول';

  @override
  String get resetSent =>
      'إذا كان هناك حساب بهذا البريد، فقد أُرسل إليه رابط إعادة التعيين.';

  @override
  String get showPassword => 'إظهار كلمة المرور';

  @override
  String get hidePassword => 'إخفاء كلمة المرور';

  @override
  String get validationRequired => 'هذا الحقل مطلوب.';

  @override
  String get validationEmail => 'أدخل بريدًا إلكترونيًا صحيحًا.';

  @override
  String get validationPasswordShort => 'استخدم 8 أحرف على الأقل.';

  @override
  String get validationPasswordMismatch => 'كلمتا المرور غير متطابقتين.';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get accountTitle => 'الحساب';

  @override
  String signedInAs(String email) {
    return 'مسجّل الدخول باسم $email';
  }

  @override
  String get emailNotVerifiedBanner =>
      'لم يتم تأكيد بريدك الإلكتروني بعد. تحقق من صندوق الوارد للعثور على رابط التأكيد.';

  @override
  String get resendVerification => 'إعادة إرسال الرسالة';

  @override
  String get verificationSent => 'تم إرسال رسالة التأكيد.';

  @override
  String get authErrorInvalidCredentials =>
      'البريد الإلكتروني أو كلمة المرور غير صحيحة.';

  @override
  String get authErrorEmailInUse => 'يوجد حساب بهذا البريد بالفعل.';

  @override
  String get authErrorWeakPassword =>
      'كلمة المرور ضعيفة جدًا. استخدم 8 أحرف على الأقل.';

  @override
  String get authErrorInvalidEmail => 'صيغة البريد الإلكتروني غير صحيحة.';

  @override
  String get authErrorUserDisabled => 'تم تعطيل هذا الحساب. تواصل مع النادي.';

  @override
  String get authErrorTooManyRequests =>
      'محاولات كثيرة. حاول مرة أخرى بعد قليل.';

  @override
  String get authErrorNetwork =>
      'تعذّر الاتصال. تحقق من الإنترنت وحاول مجددًا.';

  @override
  String get authErrorUnknown => 'حدث خطأ غير متوقع. حاول مرة أخرى.';
}
