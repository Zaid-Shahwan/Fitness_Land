import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/validators.dart';
import '../../../l10n/app_localizations.dart';
import '../../../services/firebase/firebase_providers.dart';
import '../../../shared/widgets/password_field.dart';
import 'widgets/auth_scaffold.dart';

class SignUpPage extends ConsumerStatefulWidget {
  const SignUpPage({super.key});

  @override
  ConsumerState<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<SignUpPage> {
  final _formKey = GlobalKey<FormState>();

  final _membershipController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _membershipController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String? _normalizeJordanianPhone(String value) {
    var phone = value.trim().replaceAll(RegExp(r'[\s()\-]'), '');

    if (phone.startsWith('00')) {
      phone = '+${phone.substring(2)}';
    }

    if (phone.startsWith('07')) {
      phone = '+962${phone.substring(1)}';
    } else if (phone.startsWith('9627')) {
      phone = '+$phone';
    }

    if (!RegExp(r'^\+9627\d{8}$').hasMatch(phone)) {
      return null;
    }

    return phone;
  }

  Future<void> _continue() async {
    FocusScope.of(context).unfocus();

    if (_isLoading || !_formKey.currentState!.validate()) {
      return;
    }

    final membershipNumber = _membershipController.text.trim().toUpperCase();
    final initialPassword = _passwordController.text;
    final phoneNumber = _normalizeJordanianPhone(_phoneController.text);

    if (initialPassword != membershipNumber) {
      _showMessage('Your initial password must match your membership number.');
      return;
    }

    if (phoneNumber == null) {
      _showMessage('Enter a valid Jordanian mobile number, e.g. 0791234567.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Step 1: Check the membership and registered phone with the backend.
      await ref
          .read(memberAuthApiProvider)
          .checkActivation(
            membershipNumber: membershipNumber,
            initialPassword: initialPassword,
            phoneNumber: phoneNumber,
          );

      if (!mounted) return;

      // Step 2: Send the Firebase phone verification SMS.
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) {
          // Do not sign in here. The activation flow must finish first.
        },

        verificationFailed: (FirebaseAuthException error) {
          debugPrint('Firebase Phone Auth Error: ${error.code}');
          debugPrint('Firebase Phone Auth Message: ${error.message}');

          if (!mounted) return;

          setState(() => _isLoading = false);

          _showMessage(
            'Firebase error: ${error.code}\n'
            '${error.message ?? "Unknown error"}',
          );
        },

        codeSent: (String verificationId, int? resendToken) {
          if (!mounted) return;

          setState(() => _isLoading = false);

          context.push(
            AppRoutes.phoneVerification,
            extra: {
              'verificationId': verificationId,
              'membershipNumber': membershipNumber,
              'phoneNumber': phoneNumber,
              'resendToken': resendToken,
            },
          );
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          // The user can enter the SMS code manually.
        },
      );
    } catch (_) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      _showMessage(
        'We could not verify your membership details. '
        'Check your membership number and registered phone.',
      );
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return AuthScaffold(
      title: l10n.signUpTitle,
      subtitle: l10n.signUpSubtitle,
      showBackButton: true,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.primary.withValues(alpha: 0.12)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.card_membership_rounded,
                  color: colors.primary,
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.membershipNumberLabel,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.initialPasswordHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Text(
          l10n.signUpTitle,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          l10n.signUpSubtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 22),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('membershipNumberField'),
                controller: _membershipController,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                validator: (value) => Validators.notEmpty(l10n, value),
                decoration: InputDecoration(
                  labelText: l10n.membershipNumberLabel,
                  prefixIcon: const Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              PasswordField(
                key: const Key('passwordField'),
                controller: _passwordController,
                label: l10n.passwordLabel,
                textInputAction: TextInputAction.next,
                validator: (value) => Validators.notEmpty(l10n, value),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('phoneNumberField'),
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.telephoneNumber],
                validator: (value) => Validators.notEmpty(l10n, value),
                decoration: InputDecoration(
                  labelText: l10n.phoneNumberLabel,
                  prefixIcon: const Icon(Icons.phone_iphone_rounded),
                  hintText: '+962 7X XXX XXXX',
                ),
                onFieldSubmitted: (_) => _continue(),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: _isLoading ? null : _continue,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sms_outlined, size: 20),
                  label: Text(
                    _isLoading
                        ? 'Please wait...'
                        : l10n.sendVerificationCodeButton,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(l10n.haveAccountPrompt, style: theme.textTheme.bodyMedium),
              TextButton(
                onPressed: () => context.pop(),
                child: Text(
                  l10n.signInButton,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
