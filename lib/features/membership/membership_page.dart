import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/app_localizations.dart';
import '../authentication/application/auth_providers.dart';
import 'membership_summary.dart';
import 'membership_format.dart';

/// Await the current authorized session, rather than displaying retained data
/// from an earlier account while authentication dependencies are changing.
final membershipDetailsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>?, String>((ref, uid) async {
      final user = await ref.watch(authStateProvider.future);
      if (user?.uid != uid) return null;
      final access = await ref.watch(accountAccessProvider.future);
      if (ref.read(authStateProvider).value?.uid != uid ||
          access['role'] != 'member') {
        return null;
      }
      final member = access['member'];
      return member is Map<String, dynamic> ? member : null;
    });

class MembershipDetails extends StatelessWidget {
  const MembershipDetails({super.key, required this.member});
  final Map<String, dynamic> member;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final summary = MembershipSummary(member);
    final fraction = summary.elapsedFraction;
    final status = summary.status;
    final warning = [
      'expiring_soon',
      'upcoming',
      'pending_activation',
    ].contains(status);
    final stopped = [
      'expired',
      'suspended',
      'cancelled',
      'deleting',
    ].contains(status);
    final accent = stopped
        ? const Color(0xFFFFB4AB)
        : warning
        ? const Color(0xFFFFD99D)
        : const Color(0xFF96E4C1);
    final icon = stopped
        ? Icons.info_outline_rounded
        : warning
        ? Icons.schedule_rounded
        : Icons.verified_outlined;
    final details = {
      l.membershipNumber: member['membershipNumber']?.toString() ?? '—',
      l.membershipFullName: member['fullName']?.toString() ?? '—',
      l.membershipPlan: membershipPlan(context, member),
      l.membershipStart: membershipDate(context, summary.displayStart),
      l.membershipExpiry: membershipDate(context, summary.displayEnd),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: stopped
                  ? const [Color(0xFF342D3C), Color(0xFF4C3846)]
                  : const [Color(0xFF102B49), Color(0xFF235F97)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      membershipStatus(context, status),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                summary.remainingDays == null
                    ? '—'
                    : MaterialLocalizations.of(
                        context,
                      ).formatDecimal(summary.remainingDays!),
                style: theme.textTheme.displaySmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                l.membershipDays,
                style: const TextStyle(color: Color(0xFFD5E7FA)),
              ),
              const SizedBox(height: 20),
              if (fraction != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.membershipElapsed,
                        style: const TextStyle(color: Color(0xFFD5E7FA)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${MaterialLocalizations.of(context).formatDecimal((fraction * 100).round())}%',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: fraction,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                  color: accent,
                  backgroundColor: const Color(0xFF56718D),
                  semanticsLabel: l.membershipElapsed,
                ),
              ] else
                Text(
                  l.membershipDatesUnavailable,
                  style: const TextStyle(color: Color(0xFFD5E7FA)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          color: theme.colorScheme.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final entry in details.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.key,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 5),
                        SelectableText(
                          entry.value.trim().isEmpty ? '—' : entry.value,
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.support_agent_rounded,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 10),
                Text(
                  l.membershipRenewTitle,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  status == 'expired'
                      ? l.membershipExpiredNotice
                      : l.membershipRenew,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class MembershipPage extends ConsumerWidget {
  const MembershipPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final auth = ref.watch(authStateProvider);
    final uid = auth.isLoading || auth.hasError ? null : auth.value?.uid;
    final details = uid == null
        ? null
        : ref.watch(membershipDetailsProvider(uid));
    Future<void> refresh() async {
      if (uid == null) return;
      ref.invalidate(accountAccessProvider);
      ref.invalidate(membershipDetailsProvider(uid));
      try {
        await ref.read(membershipDetailsProvider(uid).future);
      } catch (_) {
        /* The error state below offers retry. */
      }
    }

    Widget message(String text, IconData icon) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(icon, size: 40),
          const SizedBox(height: 16),
          Text(text, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
            label: Text(l.membershipRetry),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l.navMembership),
        actions: [
          IconButton(
            tooltip: l.membershipRefresh,
            onPressed: details?.isLoading == true ? null : refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: details == null
                      ? message(l.membershipEmpty, Icons.badge_outlined)
                      : details.when(
                          skipLoadingOnRefresh: false,
                          skipLoadingOnReload: false,
                          loading: () => Padding(
                            padding: const EdgeInsets.all(32),
                            child: Semantics(
                              label: l.membershipRefresh,
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            ),
                          ),
                          error: (_, _) => message(
                            l.membershipError,
                            Icons.cloud_off_outlined,
                          ),
                          data: (member) => member == null || member.isEmpty
                              ? message(l.membershipEmpty, Icons.badge_outlined)
                              : MembershipDetails(member: member),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
