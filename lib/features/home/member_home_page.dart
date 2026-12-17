import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_routes.dart';
import '../../l10n/app_localizations.dart';
import '../../services/firebase/firebase_providers.dart';
import '../../shared/widgets/brand_logo.dart';
import '../authentication/application/auth_providers.dart';
import 'member_pass.dart';

final memberHomeProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, uid) {
      final user = ref.watch(authStateProvider).value;
      if (user?.uid != uid) throw StateError('Member session changed');
      return ref.watch(memberAuthApiProvider).getHome();
    });

class MemberHomePage extends ConsumerWidget {
  const MemberHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final access = ref.watch(accountAccessProvider).value;
    if (user == null ||
        access?['allowed'] != true ||
        access?['role'] != 'member') {
      return const SizedBox.shrink();
    }
    final member = access?['member'] as Map<String, dynamic>?;
    final home = ref.watch(memberHomeProvider(user.uid));
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final labels = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fullName = (member?['fullName'] as String? ?? '').trim();
    final preferred = (member?['preferredName'] as String? ?? '').trim();
    final name = member?['privateGreeting'] == true
        ? ''
        : fullName.isNotEmpty
        ? fullName
        : preferred.isNotEmpty
        ? preferred
        : (user.displayName ?? '').trim();
    final greeting = ar ? 'أهلاً' : 'Welcome';

    Future<void> refresh() async {
      ref.invalidate(accountAccessProvider);
      try {
        ref.invalidate(memberHomeProvider(user.uid));
        await ref.read(memberHomeProvider(user.uid).future);
      } catch (_) {
        // The content below offers retry when the refresh fails.
      }
    }

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 52,
        title: const BrandLogo(height: 34),
        actions: [
          IconButton(
            tooltip: ar ? 'تحديث البيانات' : 'Refresh data',
            onPressed: refresh,
            iconSize: 20,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.refresh_rounded),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        name.isEmpty
                            ? greeting
                            : (ar ? '$greeting، $name' : '$greeting, $name'),
                        softWrap: true,
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ar
                            ? 'خطوة جديدة نحو هدفك، كل يوم.'
                            : 'A little progress, every day.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      MemberPass(member: member ?? const {}),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final twoColumns =
                              constraints.maxWidth >= 340 &&
                              MediaQuery.textScalerOf(context).scale(14) < 21;
                          final width = twoColumns
                              ? (constraints.maxWidth - 12) / 2
                              : constraints.maxWidth;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: width,
                                child: _Shortcut(
                                  title: labels.navWorkouts,
                                  subtitle: ar
                                      ? 'ابدأ تمرينك'
                                      : 'Make time for you',
                                  icon: Icons.fitness_center_rounded,
                                  onTap: () => context.go(AppRoutes.workouts),
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _Shortcut(
                                  title: labels.navProgress,
                                  subtitle: ar
                                      ? 'تابع إنجازاتك'
                                      : 'See how far you’ve come',
                                  icon: Icons.insights_rounded,
                                  onTap: () => context.go(AppRoutes.progress),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: home.when(
                          loading: () => const _LoadingCards(),
                          error: (_, _) => Card(
                            child: ListTile(
                              title: Text(
                                ar
                                    ? 'تعذر تحميل تحديثات النادي.'
                                    : 'Gym updates could not be loaded.',
                              ),
                              trailing: IconButton(
                                onPressed: refresh,
                                tooltip: ar ? 'إعادة المحاولة' : 'Retry',
                                icon: const Icon(Icons.refresh),
                              ),
                            ),
                          ),
                          data: (data) => _Updates(data: data, arabic: ar),
                        ),
                      ),
                    ],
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

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });
  final String title, subtitle;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: colors.primary, size: 28),
              const SizedBox(height: 16),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(subtitle, style: TextStyle(color: colors.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingCards extends StatelessWidget {
  const _LoadingCards();
  @override
  Widget build(BuildContext context) => Column(
    children: [
      const LinearProgressIndicator(),
      for (int i = 0; i < 3; i++)
        const Card(child: SizedBox(height: 76, width: double.infinity)),
    ],
  );
}

class _Updates extends StatelessWidget {
  const _Updates({required this.data, required this.arabic});
  final Map<String, dynamic> data;
  final bool arabic;
  @override
  Widget build(BuildContext context) {
    final workout = data['workout'] as Map<String, dynamic>?;
    final total = workout?['total'] as int? ?? 0;
    final completed = workout?['completed'] as int? ?? 0;
    final recent = (data['activity'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final notices = (data['announcements'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final cards = [
      _Panel(
        title: arabic ? 'تمرين اليوم' : 'Today’s workout',
        icon: Icons.fitness_center,
        children: [
          Text(
            workout?[arabic ? 'titleAr' : 'title'] as String? ??
                workout?['title'] as String? ??
                (arabic
                    ? 'لا يوجد تمرين مجدول اليوم.'
                    : 'No workout scheduled for today.'),
          ),
          if (total > 0) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: (completed / total).clamp(0.0, 1.0),
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 6),
            Text(
              arabic
                  ? 'التمارين المكتملة: $completed من $total'
                  : '$completed of $total exercises complete',
            ),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => context.go(AppRoutes.workouts),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text(
              arabic
                  ? (total > 0 ? 'عرض تمرين اليوم' : 'اختر تمرينك')
                  : (total > 0
                        ? 'Open today’s workout'
                        : 'Choose your workout'),
            ),
          ),
        ],
      ),
      _Panel(
        title: arabic ? 'النشاط الأخير' : 'Recent activity',
        icon: Icons.history,
        children: [
          if (recent.isEmpty)
            Text(
              arabic
                  ? 'لا توجد تمارين مكتملة بعد.'
                  : 'No completed workouts yet.',
            ),
          for (final item in recent)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                [
                  if (arabic && item['titleAr'] != null)
                    item['titleAr']
                  else
                    item['title'],
                  if (DateTime.tryParse(item['date'] ?? '') case final date?)
                    MaterialLocalizations.of(
                      context,
                    ).formatMediumDate(date.toLocal()),
                ].join(' · '),
              ),
            ),
        ],
      ),
      _Panel(
        title: arabic ? 'إعلانات النادي' : 'Gym announcements',
        icon: Icons.campaign_outlined,
        children: [
          if (notices.isEmpty)
            Text(
              arabic ? 'لا توجد إعلانات حالياً.' : 'No current announcements.',
            ),
          for (final notice in notices)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                [
                  notice[arabic ? 'titleAr' : 'title'],
                  notice[arabic ? 'title' : 'titleAr'],
                ].whereType<String>().firstWhere(
                  (s) => s.isNotEmpty,
                  orElse: () => '',
                ),
              ),
            ),
        ],
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth >= 720
            ? (constraints.maxWidth - 16) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        );
      },
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.icon,
    required this.children,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: Theme.of(context).colorScheme.surfaceContainerLowest,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );
}
