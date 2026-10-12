import 'package:fitness_land/app.dart';
import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_auth_repository.dart';

const _signedInUser = AuthUser(
  uid: 'u1',
  email: 'member@example.com',
  displayName: 'Test Member',
  emailVerified: true,
);

Future<void> _pumpApp(WidgetTester tester, FakeAuthRepository repo) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
      child: const FitnessLandApp(),
    ),
  );
  await tester.pump();
  await tester.pump();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('signed-out users land on the sign-in page', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());

    expect(find.byKey(const Key('emailField')), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('signed-in users see the shell with five destinations', (
    tester,
  ) async {
    await _pumpApp(tester, FakeAuthRepository(initialUser: _signedInUser));

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
  });

  testWidgets('empty sign-in form shows validation errors', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('This field is required.'), findsWidgets);
  });

  testWidgets('wrong password shows a friendly error', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());

    await tester.enterText(
      find.byKey(const Key('emailField')),
      'member@example.com',
    );
    await tester.enterText(find.byKey(const Key('passwordField')), 'wrong-pass');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Incorrect email or password.'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('valid sign-in opens the shell, sign-out returns to sign-in', (
    tester,
  ) async {
    await _pumpApp(tester, FakeAuthRepository());

    await tester.enterText(
      find.byKey(const Key('emailField')),
      'member@example.com',
    );
    await tester.enterText(find.byKey(const Key('passwordField')), 'goodpass1');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('emailField')), findsOneWidget);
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
