import 'dart:async';

import 'package:fitness_land/core/theme/app_theme.dart';
import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';
import 'package:fitness_land/features/home/member_home_page.dart';
import 'package:fitness_land/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_auth_repository.dart';

void main() {
  for (final locale in ['en', 'ar']) {
    for (final width in [320.0, 390.0, 1000.0]) {
      testWidgets('member home shows real details $locale $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final updates = Completer<Map<String, dynamic>>();
        var attempts = 0;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(
                FakeAuthRepository(
                  initialUser: const AuthUser(
                    uid: 'home-test',
                    displayName: 'Member',
                    emailVerified: true,
                  ),
                ),
              ),
              accountAccessProvider.overrideWith(
                (ref) async => {
                  'allowed': true,
                  'role': 'member',
                  'member': {
                    'fullName': 'Fitness Test Member 2',
                    'preferredName': '2',
                    'membershipNumber': 'FLTEST1002',
                    'status': 'active',
                    'remainingDays': 5,
                    'expiresAt': DateTime.now()
                        .toUtc()
                        .add(const Duration(days: 5))
                        .toIso8601String(),
                    'expirationDate': '2026-12-01',
                  },
                },
              ),
              memberHomeProvider('home-test').overrideWith(
                (ref) async => attempts++ == 0
                    ? updates.future
                    : {
                        'workout': {
                          'title': 'Strength session',
                          'titleAr': 'تمرين القوة',
                          'total': 5,
                          'completed': 2,
                        },
                        'activity': [],
                        'announcements': [],
                      },
              ),
            ],
            child: MaterialApp(
              theme: width == 390 ? AppTheme.dark : AppTheme.light,
              locale: Locale(locale),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(width == 320 ? 1.5 : 1),
                ),
                child: child!,
              ),
              home: const MemberHomePage(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        updates.completeError(StateError('Offline'));
        await tester.pumpAndSettle();
        final retry = find.byTooltip(
          locale == 'en' ? 'Retry' : 'إعادة المحاولة',
        );
        await tester.ensureVisible(retry);
        await tester.pumpAndSettle();
        await tester.tap(retry);
        await tester.pumpAndSettle();
        expect(attempts, 2);
        expect(find.textContaining('Fitness Test Member 2'), findsOneWidget);
        expect(find.text('FLTEST1002'), findsOneWidget);
        expect(
          find.textContaining(locale == 'ar' ? '٢٠٢٦' : '2026'),
          findsOneWidget,
        );
        expect(
          find.text(locale == 'en' ? 'Welcome, 2' : 'أهلاً، 2'),
          findsNothing,
        );
        expect(find.text('5'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.text(locale == 'en' ? 'Gym announcements' : 'إعلانات النادي'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
