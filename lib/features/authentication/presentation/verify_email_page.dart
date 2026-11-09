import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/errors/auth_exception.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/app_localizations.dart';
import '../application/auth_providers.dart';
import 'auth_error_text.dart';
import 'widgets/auth_scaffold.dart';

class VerifyEmailPage extends ConsumerStatefulWidget {
  const VerifyEmailPage({super.key});
  @override
  ConsumerState<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends ConsumerState<VerifyEmailPage> {
  bool _busy = false;
  int _seconds = 0;
  String? _message;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _run(send: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _run({required bool send}) async {
    if (_busy || (send && _seconds > 0)) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final repository = ref.read(authRepositoryProvider);
      if (send) {
        await repository.resendVerificationEmail();
        if (!mounted) return;
        _seconds = 60;
        _timer?.cancel();
        _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
          if (!mounted) {
            timer.cancel();
            return;
          }
          setState(() => _seconds--);
          if (_seconds <= 0) timer.cancel();
        });
        setState(() => _message = l10n.verifyEmailSent);
      } else {
        final verified = await repository.refreshVerification();
        if (!mounted) return;
        if (verified) {
          // Recheck backend authorization after refreshing the verified token,
          // even if the authentication stream does not emit another event.
          ref.invalidate(accountAccessProvider);
        }
        if (mounted && !verified) {
          setState(() => _message = l10n.verifyEmailPending);
        }
      }
    } on AuthException catch (error) {
      if (mounted) {
        setState(() => _message = authErrorMessage(l10n, error.code));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AuthScaffold(
      title: l10n.verifyEmailTitle,
      subtitle: l10n.verifyEmailBody,
      children: [
        Text(
          ref.watch(authStateProvider).value?.email ?? '',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(_message!),
          ),
        FilledButton(
          onPressed: _busy ? null : () => _run(send: false),
          child: Text(l10n.verifyEmailCheck),
        ),
        OutlinedButton(
          onPressed: _busy || _seconds > 0 ? null : () => _run(send: true),
          child: Text(
            _seconds > 0
                ? '${l10n.verificationCooldown} ($_seconds)'
                : l10n.verifyEmailSend,
          ),
        ),
        TextButton(
          onPressed: _busy
              ? null
              : () => ref.read(authRepositoryProvider).signOut(),
          child: Text(l10n.signOut),
        ),
      ],
    );
  }
}
