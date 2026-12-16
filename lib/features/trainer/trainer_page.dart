import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/firebase/firebase_providers.dart';
import '../../shared/widgets/brand_logo.dart';
import '../../shared/widgets/workspace_design.dart';
import '../../core/theme/app_spacing.dart';
import '../authentication/application/auth_providers.dart';
import '../../core/settings/settings_controller.dart';
import '../../l10n/app_localizations.dart';
import 'trainer_strings.dart';
import 'coaching_views.dart';
import 'member_progress_page.dart';
import 'workout_builder.dart';

final trainerProfileProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, uid) async {
      final user = await ref.watch(authStateProvider.future);
      if (user?.uid != uid) throw StateError('Account changed');
      final result = await ref
          .watch(adminApiServiceProvider)
          .getTrainerProfile();
      return result['trainer'] as Map<String, dynamic>;
    });

class TrainerPage extends ConsumerStatefulWidget {
  const TrainerPage({super.key});
  @override
  ConsumerState<TrainerPage> createState() => _TrainerPageState();
}

class _TrainerPageState extends ConsumerState<TrainerPage> {
  final _dashboardKey = GlobalKey<CoachDashboardState>();
  final _builderKey = GlobalKey<WorkoutBuilderState>();
  int _section = 0;
  bool _signingOut = false;
  final _visited = <int>{0};

  String? _error;
  static const sections = ['dashboard', 'members', 'builder', 'profile'];
  static const icons = [
    Icons.dashboard_outlined,
    Icons.people_outline,
    Icons.fitness_center,
    Icons.person_outline,
  ];
  Future<void> _signOut() async {
    if (!await (_builderKey.currentState?.confirmLeave() ??
            Future.value(true)) ||
        !mounted) {
      return;
    }
    setState(() {
      _signingOut = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).signOut();
    } catch (_) {
      if (mounted) setState(() => _error = 'service_unavailable');
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = TrainerStrings(context);
    final uid = ref.watch(authStateProvider).value?.uid;
    if (uid == null) return const SizedBox.shrink();
    final profile = ref.watch(trainerProfileProvider(uid));
    void select(int i) {
      setState(() {
        _section = i;
        _visited.add(i);
      });
    }

    Widget sectionContent(int section) => ContentEntrance(
      child: ListView(
        key: PageStorageKey('trainer-section-$section'),
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          Text(
            s.t(sections[section]),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          if (_error != null) Text(s.t(_error!)),
          if (section != 0 && section != 3)
            Text(s.t('placeholder'))
          else
            profile.when(
              loading: () => const ContentSkeleton(),
              error: (_, _) => Column(
                children: [
                  Text(s.t('service_unavailable')),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(trainerProfileProvider(uid)),
                    child: Text(s.t('retry')),
                  ),
                ],
              ),
              data: (p) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.page),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p['fullName'] as String,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      SelectableText(p['email'] as String),
                      const SizedBox(height: 12),
                      Text(s.t(p['status'] as String)),
                      const SizedBox(height: 12),
                      Text(s.t('welcome')),
                    ],
                  ),
                ),
              ),
            ),
          if (section == 3) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => ref
                  .read(settingsProvider.notifier)
                  .setLocale(Locale(s.ar ? 'en' : 'ar')),
              child: Text(s.ar ? 'English' : 'العربية'),
            ),
            OutlinedButton(
              onPressed: () => ref
                  .read(settingsProvider.notifier)
                  .setThemeMode(
                    Theme.of(context).brightness == Brightness.dark
                        ? ThemeMode.light
                        : ThemeMode.dark,
                  ),
              child: Text(AppLocalizations.of(context).settingsTheme),
            ),
            OutlinedButton(
              onPressed: _signingOut ? null : _signOut,
              child: Text(s.t('signOut')),
            ),
          ],
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: const BrandLogo(height: 32),
        actions: [
          IconButton(
            tooltip: s.t('refresh'),
            onPressed: () {
              _dashboardKey.currentState?.refresh();
              ref.invalidate(trainerProfileProvider(uid));
            },
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: s.t('signOut'),
            onPressed: _signingOut ? null : _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      bottomNavigationBar: WorkspaceNavigation(
        labels: s.ar
            ? const ['الرئيسية', 'الأعضاء', 'البناء', 'حسابي']
            : const ['Home', 'Members', 'Builder', 'Profile'],
        icons: icons,
        selected: _section,
        onSelect: select,
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _section,
          children: [
            for (var i = 0; i < sections.length; i++)
              _visited.contains(i)
                  ? i == 0
                        ? CoachDashboard(
                            key: _dashboardKey,
                            onCreate: () => select(2),
                          )
                        : i == 1
                        ? ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              CoachMemberSelector(
                                onProgress: (member) =>
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => TrainerMemberProgress(
                                          member: member,
                                        ),
                                      ),
                                    ),
                                onSelect: (member) {
                                  select(2);
                                  WidgetsBinding.instance.addPostFrameCallback(
                                    (_) => _builderKey.currentState
                                        ?.selectMember(member),
                                  );
                                },
                              ),
                            ],
                          )
                        : i == 2
                        ? WorkoutBuilder(
                            key: _builderKey,
                            onSent: () => _dashboardKey.currentState?.refresh(),
                          )
                        : sectionContent(i)
                  : const SizedBox.shrink(),
          ],
        ),
      ),
    );
  }
}
