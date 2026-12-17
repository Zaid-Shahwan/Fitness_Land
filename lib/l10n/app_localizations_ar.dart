// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get loginIdentifierLabel => 'البريد الإلكتروني أو رقم العضوية';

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
  String get signUpTitle => 'إعداد الحساب لأول مرة';

  @override
  String get signUpSubtitle =>
      'عند الدخول لأول مرة أدخل رقم العضوية كمعرّف وكلمة مرور مؤقتة، ثم اختر كلمة مرور شخصية جديدة.';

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
  String get passwordLabel => 'كلمة المرور';

  @override
  String get confirmPasswordLabel => 'تأكيد كلمة المرور';

  @override
  String get nameLabel => 'الاسم الكامل';

  @override
  String get signInButton => 'تسجيل الدخول';

  @override
  String get signUpButton => 'إعداد الحساب لأول مرة';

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
  String get authErrorInvalidCredentials => 'بيانات الدخول أو الرمز غير صحيحة.';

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

  @override
  String get activationCodeLabel => 'رمز التفعيل';

  @override
  String get activationFailed =>
      'تحقق من رقم العضوية وكلمة المرور. إذا أكملت الإعداد فاستخدم كلمة مرورك الشخصية.';

  @override
  String get verifyEmailTitle => 'تحقق من بريدك الإلكتروني';

  @override
  String get verifyEmailBody =>
      'افتح رابط التحقق في بريدك الإلكتروني ثم عد إلى هنا. إذا انتهت صلاحية الرابط أو كان غير صالح، اطلب رسالة جديدة.';

  @override
  String get verifyEmailSend => 'إرسال رسالة التحقق';

  @override
  String get verifyEmailCheck => 'لقد تحققت من بريدي الإلكتروني';

  @override
  String get verifyEmailSent =>
      'تم إرسال رسالة التحقق. يمكنك طلب رسالة أخرى بعد 60 ثانية.';

  @override
  String get verifyEmailPending =>
      'لم يتم التحقق من بريدك بعد. افتح أحدث رابط تحقق وحاول مرة أخرى.';

  @override
  String get verificationCooldown => 'يرجى الانتظار قبل طلب رسالة أخرى.';

  @override
  String get accessTitle => 'الوصول إلى الحساب';

  @override
  String get accessDenied =>
      'لا توجد عضوية فعالة لحسابك. تواصل مع النادي للتفعيل أو التجديد.';

  @override
  String get accessRetry => 'التحقق من الوصول مجدداً';

  @override
  String get accessError =>
      'تعذر التحقق من صلاحية الوصول. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get adminSignIn => 'دخول الإدارة';

  @override
  String get memberResetTitle => 'تعيين كلمة مرور جديدة';

  @override
  String get memberResetBody =>
      'اطلب من الاستقبال رمز إعادة تعيين بعد التحقق من هويتك، ثم أدخله مع رقم عضويتك وكلمة المرور الجديدة.';

  @override
  String get resetCodeLabel => 'رمز إعادة التعيين';

  @override
  String get temporaryPasswordLabel => 'كلمة المرور المؤقتة (رقم العضوية)';

  @override
  String get continueSetup => 'متابعة';

  @override
  String get chooseDifferentPassword =>
      'اختر من 8 إلى 128 حرفاً تختلف عن رقم عضويتك.';

  @override
  String get membershipNumber => 'رقم العضوية';

  @override
  String get membershipFullName => 'الاسم الكامل';

  @override
  String get membershipPlan => 'نوع الاشتراك';

  @override
  String get membershipStart => 'تاريخ البداية';

  @override
  String get membershipExpiry => 'تاريخ الانتهاء';

  @override
  String get membershipDays => 'الأيام المتبقية';

  @override
  String get membershipElapsed => 'المدة المنقضية';

  @override
  String get membershipActive => 'نشطة';

  @override
  String get membershipSoon => 'تنتهي قريباً';

  @override
  String get membershipExpired => 'منتهية';

  @override
  String get membershipSuspended => 'موقوفة';

  @override
  String get membershipCancelled => 'ملغاة';

  @override
  String get membershipPending => 'بانتظار التفعيل';

  @override
  String get membershipUpcoming => 'لم تبدأ بعد';

  @override
  String get membershipUnknown => 'الحالة غير متاحة';

  @override
  String get membershipRenewTitle => 'التجديد في النادي';

  @override
  String get membershipRenew =>
      'تواصل مع إدارة النادي برقم عضويتك لتجديد اشتراكك أو الاستفسار عنه.';

  @override
  String get membershipExpiredNotice =>
      'انتهى اشتراكك. تواصل مع النادي لتجديد عضويتك.';

  @override
  String get membershipDatesUnavailable =>
      'مدة الاشتراك غير متاحة. تواصل مع الإدارة للتحقق من التواريخ.';

  @override
  String get membershipEmpty =>
      'لا تتوفر تفاصيل للعضوية. تواصل مع إدارة النادي.';

  @override
  String get membershipError =>
      'تعذر تحميل عضويتك. تحقق من اتصالك وحاول مجدداً.';

  @override
  String get membershipRetry => 'إعادة المحاولة';

  @override
  String get membershipRefresh => 'تحديث العضوية';

  @override
  String get membershipMonthly => 'اشتراك شهري';

  @override
  String get membershipQuarterly => 'اشتراك ثلاثة أشهر';

  @override
  String get membershipHalfYear => 'اشتراك ستة أشهر';

  @override
  String get membershipYearly => 'اشتراك سنوي';

  @override
  String get membershipWeekly => 'اشتراك أسبوعي';

  @override
  String get membershipDaily => 'اشتراك يومي';

  @override
  String get membershipCustom => 'اشتراك النادي';

  @override
  String get navMembershipShort => 'عضويتي';
}
