// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Fitness Land';

  @override
  String get navHome => 'Home';

  @override
  String get navWorkouts => 'Workouts';

  @override
  String get navMembership => 'Membership';

  @override
  String get navProgress => 'Progress';

  @override
  String get navProfile => 'Profile';

  @override
  String get placeholderTitle => 'Coming soon';

  @override
  String get placeholderBody =>
      'This section is not built yet. It will be added in a later phase.';

  @override
  String get logoPlaceholderNotice => 'Logo placeholder';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get settingsNote =>
      'These preferences apply to this session only. Saving them between launches is added in the member app phase.';

  @override
  String get signInTitle => 'Welcome back';

  @override
  String get signInSubtitle =>
      'Sign in to continue with your workouts and membership.';

  @override
  String get signUpTitle => 'Create your account';

  @override
  String get signUpSubtitle => 'Join Fitness Land in under a minute.';

  @override
  String get resetTitle => 'Reset your password';

  @override
  String get resetSubtitle =>
      'Enter your email and we will send you a link to reset it.';

  @override
  String get emailLabel => 'Email';

  @override
  String get membershipNumberLabel => 'Membership number';

  @override
  String get phoneNumberLabel => 'Phone number';

  @override
  String get initialPasswordHint =>
      'Your initial password is your membership number.';

  @override
  String get sendVerificationCodeButton => 'Send verification code';

  @override
  String get passwordLabel => 'Password';

  @override
  String get confirmPasswordLabel => 'Confirm password';

  @override
  String get nameLabel => 'Full name';

  @override
  String get signInButton => 'Sign in';

  @override
  String get signUpButton => 'Create account';

  @override
  String get resetSendButton => 'Send reset link';

  @override
  String get forgotPasswordLink => 'Forgot password?';

  @override
  String get noAccountPrompt => 'New to Fitness Land?';

  @override
  String get haveAccountPrompt => 'Already have an account?';

  @override
  String get backToSignIn => 'Back to sign in';

  @override
  String get resetSent =>
      'If an account exists for that email, a reset link is on its way.';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get validationRequired => 'This field is required.';

  @override
  String get validationEmail => 'Enter a valid email address.';

  @override
  String get validationPasswordShort => 'Use at least 8 characters.';

  @override
  String get validationPasswordMismatch => 'The passwords do not match.';

  @override
  String get signOut => 'Sign out';

  @override
  String get accountTitle => 'Account';

  @override
  String signedInAs(String email) {
    return 'Signed in as $email';
  }

  @override
  String get emailNotVerifiedBanner =>
      'Your email is not verified yet. Check your inbox for the verification link.';

  @override
  String get resendVerification => 'Resend email';

  @override
  String get verificationSent => 'Verification email sent.';

  @override
  String get authErrorInvalidCredentials => 'Incorrect email or password.';

  @override
  String get authErrorEmailInUse =>
      'An account with this email already exists.';

  @override
  String get authErrorWeakPassword =>
      'That password is too weak. Use at least 8 characters.';

  @override
  String get authErrorInvalidEmail => 'That email address is not valid.';

  @override
  String get authErrorUserDisabled =>
      'This account has been disabled. Please contact the gym.';

  @override
  String get authErrorTooManyRequests =>
      'Too many attempts. Please try again in a few minutes.';

  @override
  String get authErrorNetwork =>
      'Could not connect. Check your internet and try again.';

  @override
  String get authErrorUnknown => 'Something went wrong. Please try again.';
}
