import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_land/core/theme/app_theme.dart';
import 'package:fitness_land/features/membership/membership_page.dart';
import 'package:fitness_land/features/membership/membership_format.dart';
import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';
import 'package:fitness_land/l10n/app_localizations.dart';

final member = <String, dynamic>{
  'fullName': 'Fitness Test Member',
  'membershipNumber': 'FL1002',
  'planId': 'month',
  'status': 'active',
  'startsAt': DateTime.now()
      .subtract(const Duration(days: 10))
      .toUtc()
      .toIso8601String(),
  'expiresAt': DateTime.now()
      .add(const Duration(days: 20))
      .toUtc()
      .toIso8601String(),
  'createdAt': '2020-01-01',
  'updatedAt': '2020-01-01',
  'activated': true,
};

Widget app(
  Widget child, {
  String locale = 'en',
  bool dark = false,
  double scale = 1,
}) => MaterialApp(
  locale: Locale(locale),
  theme: dark ? AppTheme.dark : AppTheme.light,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: child,
);
void main() {
  for (final locale in ['en', 'ar']) {
    for (final status in [
      'active',
      'expired',
      'suspended',
      'cancelled',
      'pending_activation',
    ]) {
      testWidgets(
        'membership details $locale $status fit enlarged narrow layout',
        (tester) async {
          tester.view.physicalSize = const Size(320, 800);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            app(
              Scaffold(
                body: SingleChildScrollView(
                  child: MembershipDetails(
                    member: {...member, 'status': status},
                  ),
                ),
              ),
              locale: locale,
              dark: locale == 'ar',
              scale: 2,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('FL1002'), findsOneWidget);
          expect(
            find.text(locale == 'en' ? 'Monthly membership' : 'اشتراك شهري'),
            findsOneWidget,
          );
          expect(find.text('month'), findsNothing);
          expect(find.text('Created'), findsNothing);
          expect(find.text('Last updated'), findsNothing);
          expect(find.text('Account setup'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets('loading, offline failure, retry and empty membership states', (
    tester,
  ) async {
    final pending = Completer<Map<String, dynamic>?>();
    var attempts = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => Stream.value(const AuthUser(uid: 'u1')),
          ),
          membershipDetailsProvider('u1').overrideWith(
            (ref) async => attempts++ == 0 ? pending.future : null,
          ),
          accountAccessProvider.overrideWith(
            (ref) async => {'allowed': true, 'role': 'member'},
          ),
        ],
        child: app(const MembershipPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Check your connection'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No membership details'), findsOneWidget);
    expect(attempts, 2);
  });
  testWidgets('account switch hides previous membership while access reloads', (
    tester,
  ) async {
    final users = StreamController<AuthUser?>();
    addTearDown(users.close);
    final nextAccess = Completer<Map<String, dynamic>>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => users.stream),
          accountAccessProvider.overrideWith((ref) async {
            final uid = ref.watch(authStateProvider).value?.uid;
            return uid == 'u1'
                ? {'role': 'member', 'member': member}
                : nextAccess.future;
          }),
        ],
        child: app(const MembershipPage()),
      ),
    );
    users.add(const AuthUser(uid: 'u1'));
    await tester.pumpAndSettle();
    expect(find.text('FL1002'), findsOneWidget);
    users.add(const AuthUser(uid: 'u2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('FL1002'), findsNothing);
    nextAccess.complete({'role': 'member'});
    await tester.pumpAndSettle();
    expect(find.text('FL1002'), findsNothing);
  });
  testWidgets('custom names are preserved and opaque plan IDs are hidden', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => Column(
            children: [
              Text(
                membershipPlan(context, {
                  'planName': 'Strength Plus',
                  'planId': 'x123',
                }),
              ),
              Text(membershipPlan(context, {'planId': 'x123'})),
              Text(membershipDate(context, '2026-12-01')),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Strength Plus'), findsOneWidget);
    expect(find.text('Gym membership'), findsOneWidget);
    expect(find.text('Dec 1, 2026'), findsOneWidget);
  });
}
