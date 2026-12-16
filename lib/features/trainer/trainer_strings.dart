import 'package:flutter/widgets.dart';

class TrainerStrings {
  TrainerStrings(BuildContext context)
    : ar = Localizations.localeOf(context).languageCode == 'ar';
  final bool ar;
  String t(String key) =>
      (ar ? _ar : _en)[key] ??
      (ar
          ? 'تعذر إكمال الطلب. حاول مجدداً.'
          : 'Unable to complete the request. Please retry.');
  static const _en = <String, String>{
    'member': 'Member',
    'trainer': 'Trainer',
    'admin': 'Administrator',
    'trainers': 'Trainers',
    'dashboard': 'Dashboard',
    'members': 'Members',
    'builder': 'Workout Builder',
    'library': 'Exercise Library',
    'templates': 'Program Templates',
    'profile': 'Profile',
    'foundation': 'Trainer workspace',
    'placeholder':
        'Coming in a later phase. This section is not available yet.',
    'welcome':
        'Your trainer account is ready. Create and send programs from Workout Builder.',
    'name': 'Full name',
    'email': 'Email',
    'create': 'Create trainer',
    'search': 'Search name or email',
    'details': 'Trainer details',
    'pendingSetup': 'Pending setup',
    'pendingVerification': 'Pending email verification',
    'active': 'Active',
    'disabled': 'Disabled',
    'setupNote':
        'A secure password setup email will be sent after creation. The trainer sets their password, signs in, and verifies their email. No password is shown to administrators.',
    'pendingNote':
        'Pending setup means the trainer has not signed in for the first time.',
    'send': 'Send password setup email',
    'sent':
        'Password setup email requested. Ask the trainer to check their inbox and spam folder.',
    'created':
        'Account created. Open trainer details to send password setup instructions if delivery failed.',
    'activate': 'Activate',
    'deactivate': 'Deactivate',
    'confirmDisable':
        'Deactivate this trainer? Sign-in and trainer access will be disabled and existing refresh tokens revoked.',
    'confirm': 'Confirm',
    'cancel': 'Cancel',
    'retry': 'Retry',
    'refresh': 'Refresh',
    'more': 'Load more',
    'empty': 'No trainers found on this page.',
    'verified': 'Email verified',
    'yes': 'Yes',
    'no': 'No',
    'createdAt': 'Created',
    'lastSignIn': 'Last sign-in',
    'signOut': 'Sign out',
    'required': 'Enter a full name (2–100 characters) and a valid email.',
    'trainer_exists':
        'This email already belongs to an account, or the creation details differ. Existing accounts cannot be converted.',
    'invalid_trainer': 'Check the name and email and try again.',
    'email_cooldown':
        'Please wait at least one minute before requesting another email.',
    'setup_email_unavailable':
        'Account saved, but email delivery is unavailable. Check backend email configuration and retry after one minute.',
    'trainer_disabled':
        'Activate the trainer before sending setup instructions.',
    'operation_pending':
        'An account status operation is pending. Wait two minutes, refresh, and retry the same action.',
    'resume': 'Retry pending status change',
    'service_unavailable': 'Service unavailable. Please retry.',
    'unauthorized': 'Session expired. Sign in again.',
    'admin_access_required': 'Administrator access is required.',
    'trainer_access_required': 'Active trainer access is required.',
    'verification_required': 'Verify your email before continuing.',
  };
  static const _ar = <String, String>{
    'member': 'عضو',
    'trainer': 'مدرب',
    'admin': 'مدير',
    'trainers': 'المدربون',
    'dashboard': 'الرئيسية',
    'members': 'الأعضاء',
    'builder': 'بناء البرامج',
    'library': 'مكتبة التمارين',
    'templates': 'قوالب البرامج',
    'profile': 'الملف الشخصي',
    'foundation': 'مساحة المدرب',
    'placeholder': 'ستتوفر هذه الميزة في مرحلة لاحقة. القسم غير متاح حالياً.',
    'welcome': 'حساب المدرب جاهز. أنشئ البرامج وأرسلها من قسم بناء التمارين.',
    'name': 'الاسم الكامل',
    'email': 'البريد الإلكتروني',
    'create': 'إضافة مدرب',
    'search': 'بحث بالاسم أو البريد',
    'details': 'تفاصيل المدرب',
    'pendingSetup': 'بانتظار الإعداد',
    'pendingVerification': 'بانتظار تأكيد البريد',
    'active': 'نشط',
    'disabled': 'معطّل',
    'setupNote':
        'سيُرسل بريد آمن لإعداد كلمة المرور بعد إنشاء الحساب. يختار المدرب كلمة المرور ثم يسجل الدخول ويؤكد بريده. لا تظهر كلمة المرور للمدير.',
    'pendingNote': 'بانتظار الإعداد تعني أن المدرب لم يسجل دخوله الأول بعد.',
    'send': 'إرسال تعليمات إعداد كلمة المرور',
    'sent':
        'تم طلب إرسال البريد. اطلب من المدرب التحقق من البريد الوارد والرسائل غير المرغوب فيها.',
    'created':
        'تم إنشاء الحساب. افتح تفاصيل المدرب لإرسال التعليمات إذا تعذر وصول البريد.',
    'activate': 'تفعيل',
    'deactivate': 'تعطيل',
    'confirmDisable':
        'هل تريد تعطيل المدرب؟ سيتم منع تسجيل الدخول والوصول وإلغاء رموز تجديد الجلسات.',
    'confirm': 'تأكيد',
    'cancel': 'إلغاء',
    'retry': 'إعادة المحاولة',
    'refresh': 'تحديث',
    'more': 'عرض المزيد',
    'empty': 'لا يوجد مدربون مطابقون في هذه الصفحة.',
    'verified': 'البريد مؤكد',
    'yes': 'نعم',
    'no': 'لا',
    'createdAt': 'تاريخ الإنشاء',
    'lastSignIn': 'آخر دخول',
    'signOut': 'تسجيل الخروج',
    'required': 'أدخل اسماً من حرفين إلى 100 حرف وبريداً إلكترونياً صالحاً.',
    'trainer_exists':
        'البريد مستخدم لحساب آخر أو تختلف بيانات الإنشاء. لا يمكن تحويل الحسابات الحالية.',
    'invalid_trainer': 'تحقق من الاسم والبريد وحاول مجدداً.',
    'email_cooldown': 'انتظر دقيقة واحدة على الأقل قبل طلب رسالة أخرى.',
    'setup_email_unavailable':
        'تم حفظ الحساب لكن إرسال البريد غير متاح. تحقق من إعدادات الخادم وأعد المحاولة بعد دقيقة.',
    'trainer_disabled': 'فعّل المدرب قبل إرسال تعليمات الإعداد.',
    'operation_pending':
        'يوجد تغيير حالة قيد التنفيذ. انتظر دقيقتين ثم حدّث وأعد نفس العملية.',
    'resume': 'إعادة محاولة تغيير الحالة',
    'service_unavailable': 'الخدمة غير متاحة. حاول مجدداً.',
    'unauthorized': 'انتهت الجلسة. سجل الدخول مجدداً.',
    'admin_access_required': 'يلزم حساب مدير.',
    'trainer_access_required': 'يلزم حساب مدرب نشط.',
    'verification_required': 'أكد بريدك الإلكتروني للمتابعة.',
  };
}
