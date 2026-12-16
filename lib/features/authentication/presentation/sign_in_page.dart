import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/auth_exception.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/validators.dart';
import '../../../l10n/app_localizations.dart';
import '../application/auth_providers.dart';
import '../../../shared/widgets/password_field.dart';
import 'auth_error_text.dart';
import 'widgets/auth_scaffold.dart';

class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  // Credential format selects transport only; the backend determines the role.
  bool get _usesEmail => _email.text.trim().contains('@');
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final repository = ref.read(authRepositoryProvider);
      if (_usesEmail) {
        await repository.signIn(
          email: _email.text.trim(),
          password: _password.text,
        );
      } else {
        await repository.signInMember(
          membershipNumber: _email.text.trim(),
          password: _password.text,
        );
      }
    } on AuthException catch (e) {
      if (e.code == AuthErrorCode.passwordSetupRequired && mounted) {
        context.go(AppRoutes.signUp, extra: _email.text.trim());
        return;
      }
      if (mounted) {
        setState(() => _error = authErrorMessage(l10n, e.code));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = l10n.authErrorUnknown);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AuthScaffold(
      title: l10n.signInTitle,
      subtitle: l10n.signInSubtitle,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('identifierField'),
                controller: _email,
                enabled: !_loading,
                keyboardType: TextInputType.text,
                autofillHints: const [
                  AutofillHints.username,
                  AutofillHints.email,
                ],
                autocorrect: false,
                textInputAction: TextInputAction.next,
                validator: (value) => _usesEmail
                    ? Validators.email(l10n, value)
                    : Validators.notEmpty(l10n, value),
                decoration: InputDecoration(
                  labelText: l10n.loginIdentifierLabel,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              PasswordField(
                key: const Key('passwordField'),
                controller: _password,
                label: l10n.passwordLabel,
                enabled: !_loading,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                validator: (value) => Validators.notEmpty(l10n, value),
                onSubmitted: _submit,
              ),
            ],
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: _loading
                ? null
                : () => context.push(
                    _usesEmail
                        ? AppRoutes.adminPasswordReset
                        : AppRoutes.forgotPassword,
                  ),
            child: Text(l10n.forgotPasswordLink),
          ),
        ),
        if (_error != null) ...[
          AuthErrorBanner(_error!),
          const SizedBox(height: AppSpacing.md),
        ],
        LoadingButton(
          label: l10n.signInButton,
          loading: _loading,
          onPressed: _submit,
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(l10n.noAccountPrompt),
            TextButton(
              onPressed: _loading ? null : () => context.push(AppRoutes.signUp),
              child: Text(l10n.signUpButton),
            ),
          ],
        ),
      ],
    );
  }
}
