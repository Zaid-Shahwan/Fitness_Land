import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/errors/auth_exception.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/utils/validators.dart';
import '../../../l10n/app_localizations.dart';
import '../../../services/firebase/firebase_providers.dart';
import '../../../shared/widgets/password_field.dart';
import 'auth_error_text.dart';
import 'widgets/auth_scaffold.dart';

class SignUpPage extends ConsumerStatefulWidget {
  const SignUpPage({super.key, this.resetPassword = false, this.initialMember});
  final bool resetPassword;
  final String? initialMember;
  @override
  ConsumerState<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<SignUpPage> {
  final _form = GlobalKey<FormState>();
  final _member = TextEditingController();
  final _initial = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _choosePassword = false, _loading = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _member.text = widget.initialMember ?? '';
    _initial.text = widget.initialMember ?? '';
    _choosePassword = widget.resetPassword || widget.initialMember != null;
  }

  @override
  void dispose() {
    _member.dispose();
    _initial.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !_form.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(memberAuthApiProvider);
      if (!_choosePassword) {
        await api.signIn(
          membershipNumber: _member.text,
          password: _initial.text,
        );
      } else if (widget.resetPassword) {
        await api.resetPassword(
          membershipNumber: _member.text,
          activationCode: _initial.text,
          newPassword: _password.text,
        );
      } else {
        await api.completeActivation(
          membershipNumber: _member.text,
          temporaryPassword: _initial.text,
          newPassword: _password.text,
        );
      }
    } on AuthException catch (error) {
      if (!mounted) return;
      if (error.code == AuthErrorCode.passwordSetupRequired &&
          !_choosePassword) {
        setState(() => _choosePassword = true);
      } else {
        setState(() => _error = authErrorMessage(l10n, error.code));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AuthScaffold(
      title: _choosePassword ? l10n.memberResetTitle : l10n.signUpTitle,
      subtitle: widget.resetPassword
          ? l10n.memberResetBody
          : l10n.signUpSubtitle,
      children: [
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                key: const Key('membershipNumberField'),
                controller: _member,
                enabled:
                    !_loading && (!_choosePassword || widget.resetPassword),
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: l10n.membershipNumberLabel,
                ),
                validator: (value) => Validators.notEmpty(l10n, value),
              ),
              const SizedBox(height: 16),
              if (!_choosePassword || widget.resetPassword)
                PasswordField(
                  key: const Key('temporaryPasswordField'),
                  controller: _initial,
                  enabled: !_loading,
                  label: widget.resetPassword
                      ? l10n.resetCodeLabel
                      : l10n.temporaryPasswordLabel,
                  validator: (value) => Validators.notEmpty(l10n, value),
                ),
              if (_choosePassword) ...[
                const SizedBox(height: 16),
                PasswordField(
                  key: const Key('newPasswordField'),
                  controller: _password,
                  enabled: !_loading,
                  label: l10n.passwordLabel,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: (value) {
                    final error = Validators.password(l10n, value);
                    if (error != null) return error;
                    if (value!.length > 128 ||
                        value.trim().toUpperCase() ==
                            _member.text.trim().toUpperCase()) {
                      return l10n.chooseDifferentPassword;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                PasswordField(
                  key: const Key('confirmPasswordField'),
                  controller: _confirmation,
                  enabled: !_loading,
                  label: l10n.confirmPasswordLabel,
                  validator: (value) =>
                      Validators.confirmPassword(l10n, value, _password.text),
                  onSubmitted: _submit,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (_error != null) AuthErrorBanner(_error!),
        LoadingButton(
          label: _choosePassword ? l10n.memberResetTitle : l10n.continueSetup,
          loading: _loading,
          onPressed: _submit,
        ),
        TextButton(
          onPressed: _loading ? null : () => context.go(AppRoutes.signIn),
          child: Text(l10n.backToSignIn),
        ),
      ],
    );
  }
}
