import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @loginIdentifierLabel.
  ///
  /// In en, this message translates to:
  /// **'Email or membership number'**
  String get loginIdentifierLabel;

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Fitness Land'**
  String get appName;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navWorkouts.
  ///
  /// In en, this message translates to:
  /// **'Workouts'**
  String get navWorkouts;

  /// No description provided for @navMembership.
  ///
  /// In en, this message translates to:
  /// **'Membership'**
  String get navMembership;

  /// No description provided for @navProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get navProgress;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @placeholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get placeholderTitle;

  /// No description provided for @placeholderBody.
  ///
  /// In en, this message translates to:
  /// **'This section is not built yet. It will be added in a later phase.'**
  String get placeholderBody;

  /// No description provided for @logoPlaceholderNotice.
  ///
  /// In en, this message translates to:
  /// **'Logo placeholder'**
  String get logoPlaceholderNotice;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageArabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @settingsNote.
  ///
  /// In en, this message translates to:
  /// **'These preferences apply to this session only. Saving them between launches is added in the member app phase.'**
  String get settingsNote;

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get signInTitle;

  /// No description provided for @signInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue with your workouts and membership.'**
  String get signInSubtitle;

  /// No description provided for @signUpTitle.
  ///
  /// In en, this message translates to:
  /// **'First-time setup'**
  String get signUpTitle;

  /// No description provided for @signUpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'For first access, enter your membership number as both ID and temporary password. You must then choose a new personal password.'**
  String get signUpSubtitle;

  /// No description provided for @resetTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset your password'**
  String get resetTitle;

  /// No description provided for @resetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your email and we will send you a link to reset it.'**
  String get resetSubtitle;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @membershipNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Membership number'**
  String get membershipNumberLabel;

  /// No description provided for @phoneNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneNumberLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @confirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPasswordLabel;

  /// No description provided for @nameLabel.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get nameLabel;

  /// No description provided for @signInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInButton;

  /// No description provided for @signUpButton.
  ///
  /// In en, this message translates to:
  /// **'First-time setup'**
  String get signUpButton;

  /// No description provided for @resetSendButton.
  ///
  /// In en, this message translates to:
  /// **'Send reset link'**
  String get resetSendButton;

  /// No description provided for @forgotPasswordLink.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPasswordLink;

  /// No description provided for @noAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'New to Fitness Land?'**
  String get noAccountPrompt;

  /// No description provided for @haveAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get haveAccountPrompt;

  /// No description provided for @backToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get backToSignIn;

  /// No description provided for @resetSent.
  ///
  /// In en, this message translates to:
  /// **'If an account exists for that email, a reset link is on its way.'**
  String get resetSent;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @validationRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get validationRequired;

  /// No description provided for @validationEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get validationEmail;

  /// No description provided for @validationPasswordShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters.'**
  String get validationPasswordShort;

  /// No description provided for @validationPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords do not match.'**
  String get validationPasswordMismatch;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountTitle;

  /// No description provided for @signedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {email}'**
  String signedInAs(String email);

  /// No description provided for @emailNotVerifiedBanner.
  ///
  /// In en, this message translates to:
  /// **'Your email is not verified yet. Check your inbox for the verification link.'**
  String get emailNotVerifiedBanner;

  /// No description provided for @resendVerification.
  ///
  /// In en, this message translates to:
  /// **'Resend email'**
  String get resendVerification;

  /// No description provided for @verificationSent.
  ///
  /// In en, this message translates to:
  /// **'Verification email sent.'**
  String get verificationSent;

  /// No description provided for @authErrorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Incorrect sign-in details or code.'**
  String get authErrorInvalidCredentials;

  /// No description provided for @authErrorEmailInUse.
  ///
  /// In en, this message translates to:
  /// **'An account with this email already exists.'**
  String get authErrorEmailInUse;

  /// No description provided for @authErrorWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'That password is too weak. Use at least 8 characters.'**
  String get authErrorWeakPassword;

  /// No description provided for @authErrorInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'That email address is not valid.'**
  String get authErrorInvalidEmail;

  /// No description provided for @authErrorUserDisabled.
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled. Please contact the gym.'**
  String get authErrorUserDisabled;

  /// No description provided for @authErrorTooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again in a few minutes.'**
  String get authErrorTooManyRequests;

  /// No description provided for @authErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Could not connect. Check your internet and try again.'**
  String get authErrorNetwork;

  /// No description provided for @authErrorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get authErrorUnknown;

  /// No description provided for @activationCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Activation code'**
  String get activationCodeLabel;

  /// No description provided for @activationFailed.
  ///
  /// In en, this message translates to:
  /// **'Check your membership number and password. If setup is already complete, use your personal password.'**
  String get activationFailed;

  /// No description provided for @verifyEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your email'**
  String get verifyEmailTitle;

  /// No description provided for @verifyEmailBody.
  ///
  /// In en, this message translates to:
  /// **'Open the verification link in your email, then return here. If the link expired or is invalid, request a new email.'**
  String get verifyEmailBody;

  /// No description provided for @verifyEmailSend.
  ///
  /// In en, this message translates to:
  /// **'Send verification email'**
  String get verifyEmailSend;

  /// No description provided for @verifyEmailCheck.
  ///
  /// In en, this message translates to:
  /// **'I have verified my email'**
  String get verifyEmailCheck;

  /// No description provided for @verifyEmailSent.
  ///
  /// In en, this message translates to:
  /// **'Verification email sent. You can request another after 60 seconds.'**
  String get verifyEmailSent;

  /// No description provided for @verifyEmailPending.
  ///
  /// In en, this message translates to:
  /// **'Your email is not verified yet. Open the latest email link and try again.'**
  String get verifyEmailPending;

  /// No description provided for @verificationCooldown.
  ///
  /// In en, this message translates to:
  /// **'Please wait before requesting another email.'**
  String get verificationCooldown;

  /// No description provided for @accessTitle.
  ///
  /// In en, this message translates to:
  /// **'Account access'**
  String get accessTitle;

  /// No description provided for @accessDenied.
  ///
  /// In en, this message translates to:
  /// **'Your account does not have an active membership. Contact the gym to activate or renew it.'**
  String get accessDenied;

  /// No description provided for @accessRetry.
  ///
  /// In en, this message translates to:
  /// **'Check access again'**
  String get accessRetry;

  /// No description provided for @accessError.
  ///
  /// In en, this message translates to:
  /// **'Could not check account access. Check your connection and try again.'**
  String get accessError;

  /// No description provided for @adminSignIn.
  ///
  /// In en, this message translates to:
  /// **'Administrator sign-in'**
  String get adminSignIn;

  /// No description provided for @memberResetTitle.
  ///
  /// In en, this message translates to:
  /// **'Set a new password'**
  String get memberResetTitle;

  /// No description provided for @memberResetBody.
  ///
  /// In en, this message translates to:
  /// **'Ask reception for a one-time reset code after verifying your identity, then enter it with your membership number and new password.'**
  String get memberResetBody;

  /// No description provided for @resetCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Reset code'**
  String get resetCodeLabel;

  /// No description provided for @temporaryPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Temporary password (membership number)'**
  String get temporaryPasswordLabel;

  /// No description provided for @continueSetup.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueSetup;

  /// No description provided for @chooseDifferentPassword.
  ///
  /// In en, this message translates to:
  /// **'Choose 8–128 characters, different from your membership number.'**
  String get chooseDifferentPassword;

  /// No description provided for @membershipNumber.
  ///
  /// In en, this message translates to:
  /// **'Membership number'**
  String get membershipNumber;

  /// No description provided for @membershipFullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get membershipFullName;

  /// No description provided for @membershipPlan.
  ///
  /// In en, this message translates to:
  /// **'Subscription plan'**
  String get membershipPlan;

  /// No description provided for @membershipStart.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get membershipStart;

  /// No description provided for @membershipExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expiration date'**
  String get membershipExpiry;

  /// No description provided for @membershipDays.
  ///
  /// In en, this message translates to:
  /// **'Days remaining'**
  String get membershipDays;

  /// No description provided for @membershipElapsed.
  ///
  /// In en, this message translates to:
  /// **'Subscription elapsed'**
  String get membershipElapsed;

  /// No description provided for @membershipActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get membershipActive;

  /// No description provided for @membershipSoon.
  ///
  /// In en, this message translates to:
  /// **'Expiring soon'**
  String get membershipSoon;

  /// No description provided for @membershipExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get membershipExpired;

  /// No description provided for @membershipSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get membershipSuspended;

  /// No description provided for @membershipCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get membershipCancelled;

  /// No description provided for @membershipPending.
  ///
  /// In en, this message translates to:
  /// **'Pending activation'**
  String get membershipPending;

  /// No description provided for @membershipUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Not started yet'**
  String get membershipUpcoming;

  /// No description provided for @membershipUnknown.
  ///
  /// In en, this message translates to:
  /// **'Status unavailable'**
  String get membershipUnknown;

  /// No description provided for @membershipRenewTitle.
  ///
  /// In en, this message translates to:
  /// **'Renew at the gym'**
  String get membershipRenewTitle;

  /// No description provided for @membershipRenew.
  ///
  /// In en, this message translates to:
  /// **'Contact gym administration with your membership number to renew or discuss your subscription.'**
  String get membershipRenew;

  /// No description provided for @membershipExpiredNotice.
  ///
  /// In en, this message translates to:
  /// **'Your subscription has expired. Contact the gym to renew your membership.'**
  String get membershipExpiredNotice;

  /// No description provided for @membershipDatesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Subscription duration is unavailable. Contact administration to check your dates.'**
  String get membershipDatesUnavailable;

  /// No description provided for @membershipEmpty.
  ///
  /// In en, this message translates to:
  /// **'No membership details are available. Contact gym administration.'**
  String get membershipEmpty;

  /// No description provided for @membershipError.
  ///
  /// In en, this message translates to:
  /// **'Could not load your membership. Check your connection and try again.'**
  String get membershipError;

  /// No description provided for @membershipRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get membershipRetry;

  /// No description provided for @membershipRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh membership'**
  String get membershipRefresh;

  /// No description provided for @membershipMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly membership'**
  String get membershipMonthly;

  /// No description provided for @membershipQuarterly.
  ///
  /// In en, this message translates to:
  /// **'Three-month membership'**
  String get membershipQuarterly;

  /// No description provided for @membershipHalfYear.
  ///
  /// In en, this message translates to:
  /// **'Six-month membership'**
  String get membershipHalfYear;

  /// No description provided for @membershipYearly.
  ///
  /// In en, this message translates to:
  /// **'Annual membership'**
  String get membershipYearly;

  /// No description provided for @membershipWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly membership'**
  String get membershipWeekly;

  /// No description provided for @membershipDaily.
  ///
  /// In en, this message translates to:
  /// **'Day membership'**
  String get membershipDaily;

  /// No description provided for @membershipCustom.
  ///
  /// In en, this message translates to:
  /// **'Gym membership'**
  String get membershipCustom;

  /// No description provided for @navMembershipShort.
  ///
  /// In en, this message translates to:
  /// **'My pass'**
  String get navMembershipShort;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
