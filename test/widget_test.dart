import 'package:fitness_land/app.dart';
import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';
import 'package:fitness_land/features/profile/application/profile_providers.dart';
import 'package:fitness_land/features/home/member_home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_auth_repository.dart';

const _signedInUser = AuthUser(
  uid: 'u1',
  displayName: 'Test Member',
  emailVerified: true,
);

Future<void> _pumpApp(
  WidgetTester tester,
  FakeAuthRepository repo, {
  bool allowed = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        memberHomeProvider('u1').overrideWith(
          (ref) async => {
            'workout': {
              'title': 'Strength session',
              'total': 5,
              'completed': 2,
            },
            'activity': <Map<String, dynamic>>[],
            'announcements': <Map<String, dynamic>>[],
          },
        ),
        memberProfileProvider(
          'u1',
        ).overrideWith((ref) => const AsyncData(null)),
        accountAccessProvider.overrideWith(
          (ref) async => {'allowed': allowed, 'role': 'member'},
        ),
      ],
      child: const FitnessLandApp(),
    ),
  );
  await tester.pump();
  await tester.pump();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'temporary password opens required password setup without app access',
    (tester) async {
      await _pumpApp(tester, FakeAuthRepository());
      await tester.enterText(find.byKey(const Key('identifierField')), '7');
      await tester.enterText(find.byKey(const Key('passwordField')), '7');
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('newPasswordField')), findsOneWidget);
      expect(find.byKey(const Key('confirmPasswordField')), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    },
  );
  testWidgets(
    'verified users without membership access cannot enter the shell',
    (tester) async {
      await _pumpApp(
        tester,
        FakeAuthRepository(initialUser: _signedInUser),
        allowed: false,
      );
      expect(find.text('Account access'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    },
  );

  testWidgets('signed-out users land on the sign-in page', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());

    expect(find.byKey(const Key('identifierField')), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  for (final identifier in ['FL001', 'coach@example.test']) {
    testWidgets('shared form preserves recovery for $identifier', (
      tester,
    ) async {
      await _pumpApp(tester, FakeAuthRepository());
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('Email or membership number'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('identifierField')),
        identifier,
      );
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('identifierField')), findsNothing);
      expect(
        find.byKey(
          Key(
            identifier.contains('@') ? 'emailField' : 'membershipNumberField',
          ),
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('signed-in users see the shell with five destinations', (
    tester,
  ) async {
    await _pumpApp(tester, FakeAuthRepository(initialUser: _signedInUser));

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.text('Welcome, Test Member'), findsOneWidget);
    expect(find.text('Strength session'), findsOneWidget);
    expect(find.text('2 of 5 exercises complete'), findsOneWidget);
    await tester.tap(find.text('Membership details'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
  });

  testWidgets('empty sign-in form shows validation errors', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('This field is required.'), findsWidgets);
  });

  testWidgets('wrong password shows a friendly error', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());

    await tester.enterText(find.byKey(const Key('identifierField')), 'FL001');
    await tester.enterText(
      find.byKey(const Key('passwordField')),
      'wrong-pass',
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Incorrect sign-in details or code.'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('valid sign-in opens the shell, sign-out returns to sign-in', (
    tester,
  ) async {
    await _pumpApp(tester, FakeAuthRepository());

    await tester.enterText(find.byKey(const Key('identifierField')), 'FL001');
    await tester.enterText(find.byKey(const Key('passwordField')), 'goodpass1');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('identifierField')), findsOneWidget);
  });

  testWidgets('switching to Arabic flips the layout to RTL', (tester) async {
    await _pumpApp(tester, FakeAuthRepository(initialUser: _signedInUser));

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    final direction = Directionality.of(
      tester.element(find.byType(NavigationBar)),
    );
    expect(direction, TextDirection.rtl);
  });
}
