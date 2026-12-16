import 'package:fitness_land/app.dart';
import 'package:fitness_land/features/admin/membership_plans_page.dart';
import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';
import 'package:fitness_land/features/membership/membership_page.dart';
import 'package:fitness_land/l10n/app_localizations.dart';
import 'package:fitness_land/services/firebase/admin_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_auth_repository.dart';

class PlansApi extends Fake implements AdminApiService {
  Map<String, dynamic>? saved;
  @override
  Future<Map<String, dynamic>> getPlans() async => {
    'plans': [if (saved != null) saved],
  };
  @override
  Future<Map<String, dynamic>> savePlan(
    String id,
    Map<String, dynamic> plan,
  ) async {
    saved = {'id': id, ...plan};
    return {'saved': true};
  }
}

const expiredMember = <String, dynamic>{
  'membershipNumber': '7',
  'fullName': 'Test Member',
  'status': 'expired',
  'remainingDays': 0,
  'activated': true,
  'expirationDate': '2026-01-01',
};

void main() {
  testWidgets(
    'expired member sees renewal details but cannot enter protected shell',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              FakeAuthRepository(initialUser: const AuthUser(uid: 'u1')),
            ),
            accountAccessProvider.overrideWith(
              (ref) async => {
                'allowed': false,
                'role': 'member',
                'member': expiredMember,
              },
            ),
          ],
          child: const FitnessLandApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MembershipDetails), findsOneWidget);
      expect(
        find.text(
          'Your subscription has expired. Contact the gym to renew your membership.',
        ),
        findsOneWidget,
      );
      expect(find.text('Jan 1, 2026'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    },
  );

  testWidgets('membership details render Arabic on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: MembershipDetails(member: expiredMember),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('منتهية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin can configure a plan and save its duration', (
    tester,
  ) async {
    final api = PlansApi();
    await tester.pumpWidget(MaterialApp(home: MembershipPlansPage(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add plan'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'monthly');
    await tester.enterText(fields.at(1), 'Monthly membership');
    await tester.enterText(fields.at(2), '30');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(api.saved?['durationDays'], 30);
    expect(api.saved?['active'], true);
    expect(find.text('Monthly membership'), findsOneWidget);
  });
}
