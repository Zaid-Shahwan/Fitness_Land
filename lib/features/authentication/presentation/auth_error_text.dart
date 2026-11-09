import '../../../core/errors/auth_exception.dart';
import '../../../l10n/app_localizations.dart';

String authErrorMessage(AppLocalizations l10n, AuthErrorCode code) {
  switch (code) {
    case AuthErrorCode.passwordSetupRequired:
      return l10n.signUpSubtitle;
    case AuthErrorCode.invalidCredentials:
      return l10n.authErrorInvalidCredentials;
    case AuthErrorCode.emailInUse:
      return l10n.authErrorEmailInUse;
    case AuthErrorCode.weakPassword:
      return l10n.authErrorWeakPassword;
    case AuthErrorCode.invalidEmail:
      return l10n.authErrorInvalidEmail;
    case AuthErrorCode.userDisabled:
      return l10n.authErrorUserDisabled;
    case AuthErrorCode.tooManyRequests:
      return l10n.authErrorTooManyRequests;
    case AuthErrorCode.network:
      return l10n.authErrorNetwork;
    case AuthErrorCode.unknown:
      return l10n.authErrorUnknown;
  }
}
