import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../l10n/app_localizations.dart';
import '../application/auth_providers.dart';
import 'widgets/auth_scaffold.dart';
import '../../membership/membership_page.dart';

class AccountAccessPage extends ConsumerWidget {
  const AccountAccessPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final access = ref.watch(accountAccessProvider);
    final member = access.value?['member'];

    return AuthScaffold(
      title: l10n.accessTitle,
      subtitle: access.hasError ? l10n.accessError : l10n.accessDenied,
      children: [
        if (member is Map<String, dynamic>)
          MembershipDetails(member: member),

        FilledButton(
          onPressed: () => ref.invalidate(accountAccessProvider),
          child: Text(l10n.accessRetry),
        ),

        TextButton(
          onPressed: () =>
              ref.read(authRepositoryProvider).signOut(),
          child: Text(l10n.signOut),
        ),
      ],
    );
  }
}
