import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';
import 'package:fitness_land/features/authentication/presentation/verify_email_page.dart';
import 'package:fitness_land/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_auth_repository.dart';

class VerificationRepository extends FakeAuthRepository {
  VerificationRepository()
    : super(
        initialUser: const AuthUser(uid: 'admin1', email: 'admin@example.com'),
      );

  int emailsSent = 0;
  bool verified = false;

  @override
  Future<void> resendVerificationEmail() async {
    emailsSent++;
  }

  // Deliberately emits no auth event: the page must refresh authorization.
  @override
  Future<bool> refreshVerification() async => verified;
}

void main() {
  testWidgets('verification refreshes access only after email is verified', (
    tester,
  ) async {
    final repository = VerificationRepository();
    var accessChecks = 0;
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        accountAccessProvider.overrideWith((ref) async {
          accessChecks++;
          return {'allowed': repository.verified, 'role': 'admin'};
        }),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(accountAccessProvider, (_, _) {});
    addTearDown(subscription.close);
    await container.read(accountAccessProvider.future);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: VerifyEmailPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.emailsSent, 1);
    await tester.tap(find.text('I have verified my email'));
    await tester.pumpAndSettle();
    expect(accessChecks, 1);
    repository.verified = true;
    await tester.tap(find.text('I have verified my email'));
    await tester.pumpAndSettle();
    expect(accessChecks, 2);
    expect(container.read(accountAccessProvider).value?['allowed'], true);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
