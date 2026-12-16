// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get loginIdentifierLabel => 'Email or membership number';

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
  String get signUpTitle => 'First-time setup';

  @override
  String get signUpSubtitle =>
      'For first access, enter your membership number as both ID and temporary password. You must then choose a new personal password.';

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
  String get passwordLabel => 'Password';

  @override
  String get confirmPasswordLabel => 'Confirm password';

  @override
  String get nameLabel => 'Full name';

  @override
  String get signInButton => 'Sign in';

  @override
  String get signUpButton => 'First-time setup';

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
  String get authErrorInvalidCredentials =>
      'Incorrect sign-in details or code.';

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

  @override
  String get activationCodeLabel => 'Activation code';

  @override
  String get activationFailed =>
      'Check your membership number and password. If setup is already complete, use your personal password.';

  @override
  String get verifyEmailTitle => 'Verify your email';

  @override
  String get verifyEmailBody =>
      'Open the verification link in your email, then return here. If the link expired or is invalid, request a new email.';

  @override
  String get verifyEmailSend => 'Send verification email';

  @override
  String get verifyEmailCheck => 'I have verified my email';

  @override
  String get verifyEmailSent =>
      'Verification email sent. You can request another after 60 seconds.';

  @override
  String get verifyEmailPending =>
      'Your email is not verified yet. Open the latest email link and try again.';

  @override
  String get verificationCooldown =>
      'Please wait before requesting another email.';

  @override
  String get accessTitle => 'Account access';

  @override
  String get accessDenied =>
      'Your account does not have an active membership. Contact the gym to activate or renew it.';

  @override
  String get accessRetry => 'Check access again';

  @override
  String get accessError =>
      'Could not check account access. Check your connection and try again.';

  @override
  String get adminSignIn => 'Administrator sign-in';

  @override
  String get memberResetTitle => 'Set a new password';

  @override
  String get memberResetBody =>
      'Ask reception for a one-time reset code after verifying your identity, then enter it with your membership number and new password.';

  @override
  String get resetCodeLabel => 'Reset code';

  @override
  String get temporaryPasswordLabel => 'Temporary password (membership number)';

  @override
  String get continueSetup => 'Continue';

  @override
  String get chooseDifferentPassword =>
      'Choose 8–128 characters, different from your membership number.';

  @override
  String get membershipNumber => 'Membership number';

  @override
  String get membershipFullName => 'Full name';

  @override
  String get membershipPlan => 'Subscription plan';

  @override
  String get membershipStart => 'Start date';

  @override
  String get membershipExpiry => 'Expiration date';

  @override
  String get membershipDays => 'Days remaining';

  @override
  String get membershipElapsed => 'Subscription elapsed';

  @override
  String get membershipActive => 'Active';

  @override
  String get membershipSoon => 'Expiring soon';

  @override
  String get membershipExpired => 'Expired';

  @override
  String get membershipSuspended => 'Suspended';

  @override
  String get membershipCancelled => 'Cancelled';

  @override
  String get membershipPending => 'Pending activation';

  @override
  String get membershipUpcoming => 'Not started yet';

  @override
  String get membershipUnknown => 'Status unavailable';

  @override
  String get membershipRenewTitle => 'Renew at the gym';

  @override
  String get membershipRenew =>
      'Contact gym administration with your membership number to renew or discuss your subscription.';

  @override
  String get membershipExpiredNotice =>
      'Your subscription has expired. Contact the gym to renew your membership.';

  @override
  String get membershipDatesUnavailable =>
      'Subscription duration is unavailable. Contact administration to check your dates.';

  @override
  String get membershipEmpty =>
      'No membership details are available. Contact gym administration.';

  @override
  String get membershipError =>
      'Could not load your membership. Check your connection and try again.';

  @override
  String get membershipRetry => 'Try again';

  @override
  String get membershipRefresh => 'Refresh membership';

  @override
  String get membershipMonthly => 'Monthly membership';

  @override
  String get membershipQuarterly => 'Three-month membership';

  @override
  String get membershipHalfYear => 'Six-month membership';

  @override
  String get membershipYearly => 'Annual membership';

  @override
  String get membershipWeekly => 'Weekly membership';

  @override
  String get membershipDaily => 'Day membership';

  @override
  String get membershipCustom => 'Gym membership';

  @override
  String get navMembershipShort => 'My pass';
}
