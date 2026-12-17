import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../authentication/application/auth_providers.dart';
import 'package:go_router/go_router.dart';
import '../workouts/workout_notifications.dart';

import '../../l10n/app_localizations.dart';

/// Bottom navigation with the five primary destinations.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.uid;
    final unread = uid == null
        ? 0
        : (ref.watch(workoutInboxProvider(uid)).value?['unread'] as int? ?? 0);
    final l10n = AppLocalizations.of(context);
    final labels = [
      l10n.navHome,
      l10n.navWorkouts,
      l10n.navMembershipShort,
      l10n.navProgress,
      l10n.navProfile,
    ];
    final scale = MediaQuery.textScalerOf(context);
    final fontSize = scale.scale(12);
    final labelStyle = Theme.of(
      context,
    ).textTheme.labelMedium!.copyWith(fontSize: fontSize);
    double itemWidth = 60;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: labelStyle),
        textDirection: Directionality.of(context),
      )..layout();
      if (painter.width + 20 > itemWidth) itemWidth = painter.width + 20;
      painter.dispose();
    }
    return Scaffold(
      body: WorkoutNotificationSession(child: navigationShell),
      bottomNavigationBar: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: (itemWidth * 5).clamp(constraints.maxWidth, double.infinity),
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.noScaling),
              child: NavigationBar(
                height: 56 + fontSize * 1.5,
                labelTextStyle: WidgetStatePropertyAll(labelStyle),
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: (index) {
                  if (index == 1 && uid != null) {
                    ref.invalidate(workoutInboxProvider(uid));
                  }
                  navigationShell.goBranch(
                    index,
                    initialLocation: index == navigationShell.currentIndex,
                  );
                },
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.home_outlined),
                    selectedIcon: const Icon(Icons.home),
                    label: l10n.navHome,
                  ),
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: unread > 0,
                      label: Text('$unread'),
                      child: const Icon(Icons.fitness_center_outlined),
                    ),
                    selectedIcon: const Icon(Icons.fitness_center),
                    label: l10n.navWorkouts,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.card_membership_outlined),
                    selectedIcon: const Icon(Icons.card_membership),
                    label: l10n.navMembershipShort,
                    tooltip: l10n.navMembership,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.insights_outlined),
                    selectedIcon: const Icon(Icons.insights),
                    label: l10n.navProgress,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.person_outline),
                    selectedIcon: const Icon(Icons.person),
                    label: l10n.navProfile,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
