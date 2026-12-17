import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_land/app.dart';
import 'package:fitness_land/core/routing/app_router.dart';
import 'package:fitness_land/core/theme/app_theme.dart';
import 'package:fitness_land/features/admin/admin_trainers_panel.dart';
import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';
import 'package:fitness_land/features/authentication/presentation/verify_email_page.dart';
import 'package:fitness_land/features/trainer/trainer_page.dart';
import 'package:fitness_land/l10n/app_localizations.dart';
import 'package:fitness_land/services/firebase/admin_api_service.dart';
import 'package:fitness_land/services/firebase/firebase_providers.dart';
import 'helpers/fake_auth_repository.dart';
import 'admin_test.dart' as admin_test;

Map<String, dynamic> trainer({
  String uid = 'coach',
  String name = 'Coach Example',
}) => {
  'uid': uid,
  'fullName': name,
  'email': '$uid@example.test',
  'status': 'active',
  'isActive': true,
  'emailVerified': true,
  'managementPending': false,
};

class TrainerAdminFake extends admin_test.FakeAdminApi {
  @override
  Future<Map<String, dynamic>> trainingRequest(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async => path == 'workflow/dashboard'
      ? {
          'members': 0,
          'active': 0,
          'awaiting': 0,
          'completed': 0,
          'activity': [],
        }
      : {'items': [], 'nextCursor': null};
  bool fail = false;
  String? search;
  int created = 0, emails = 0, disabled = 0;
  final records = <Map<String, dynamic>>[trainer()];
  @override
  Future<Map<String, dynamic>> getTrainers({
    String query = '',
    String? cursor,
  }) async {
    if (fail) throw const AdminApiException('service_unavailable');
    search = query;
    return {
      'trainers': records
          .where((t) => '${t['fullName']} ${t['email']}'.contains(query))
          .toList(),
      'nextCursor': null,
    };
  }

  @override
  Future<Map<String, dynamic>> createTrainer(String name, String email) async {
    created++;
    final t = trainer(uid: 'new', name: name)..['email'] = email;
    records.add(t);
    return {'trainer': t};
  }

  @override
  Future<Map<String, dynamic>> sendTrainerSetup(
    String uid,
    String locale,
  ) async {
    emails++;
    return {'sent': true};
  }

  @override
  Future<Map<String, dynamic>> setTrainerActive(String uid, bool active) async {
    if (!active) disabled++;
    final t = records.firstWhere((t) => t['uid'] == uid);
    t['isActive'] = active;
    t['status'] = active ? 'active' : 'disabled';
    return {'trainer': t};
  }

  @override
  Future<Map<String, dynamic>> getTrainer(String uid) async => {
    'trainer': records.firstWhere((t) => t['uid'] == uid),
  };
}

class SwitchingAuth extends FakeAuthRepository {
  AuthUser? current;
  String signInUid = 'coach';
  final events = StreamController<AuthUser?>.broadcast();
  void switchTo(AuthUser? user) {
    current = user;
    events.add(user);
  }

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield current;
    yield* events.stream;
  }

  @override
  Future<void> signOut() async => switchTo(null);
  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async =>
      switchTo(AuthUser(uid: signInUid, email: email, emailVerified: true));
}

Future<void> pumpRoutes(WidgetTester tester, SwitchingAuth repo) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        adminApiServiceProvider.overrideWithValue(TrainerAdminFake()),
        accountAccessProvider.overrideWith((ref) async {
          final u = ref.watch(authStateProvider).value;
          final role = u?.uid == 'admin'
              ? 'admin'
              : u?.uid == 'member'
              ? 'member'
              : 'trainer';
          return {
            'allowed': u != null && u.emailVerified,
            'role': role,
            'requiresVerification': u != null && !u.emailVerified,
            '_sessionUid': u?.uid,
          };
        }),
        trainerProfileProvider('coach').overrideWith((ref) async => trainer()),
        trainerProfileProvider('other').overrideWith(
          (ref) async => trainer(uid: 'other', name: 'Different Coach'),
        ),
      ],
      child: const FitnessLandApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final locale in ['en', 'ar']) {
    for (final size in [const Size(320, 740), const Size(1100, 600)]) {
      testWidgets('trainer shell supports $locale $size and large text', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repo = FakeAuthRepository(
          initialUser: const AuthUser(uid: 'coach', emailVerified: true),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(repo),
              adminApiServiceProvider.overrideWithValue(TrainerAdminFake()),
              trainerProfileProvider(
                'coach',
              ).overrideWith((ref) async => trainer()),
            ],
            child: MaterialApp(
              locale: Locale(locale),
              theme: AppTheme.dark,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: const TrainerPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(Drawer), findsNothing);
        for (var i = 0; i < 4; i++) {
          expect(find.byKey(Key('trainer-tab-$i')), findsOneWidget);
          expect(
            tester.getSize(find.byKey(Key('trainer-tab-$i'))).height,
            greaterThanOrEqualTo(48),
          );
        }
        await tester.tap(find.byKey(const Key('trainer-tab-2')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            locale == 'en' ? 'Workout Builder' : 'بناء برنامج التمارين',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
    testWidgets('administrator trainers list supports $locale narrow layout', (
      tester,
    ) async {
      final api = TrainerAdminFake();
      await admin_test.pumpAdmin(
        tester,
        api,
        Scaffold(body: AdminTrainersPanel(api: api)),
        size: const Size(320, 740),
        locale: Locale(locale),
        textScale: 2,
      );
      expect(find.text('Coach Example'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'administrator can create, send setup, search and confirm deactivation',
    (tester) async {
      final api = TrainerAdminFake();
      await admin_test.pumpAdmin(
        tester,
        api,
        Scaffold(body: AdminTrainersPanel(api: api)),
      );
      await tester.tap(find.text('Create trainer'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Full name'),
        'New Coach',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Email'),
        'new@example.test',
      );
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Create trainer'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Create trainer'));
      await tester.pumpAndSettle();
      expect(api.created, 1);
      expect(api.emails, 1);
      expect(find.text('Trainer details'), findsOneWidget);
      await tester.ensureVisible(find.text('Deactivate'));
      await tester.tap(find.text('Deactivate'));
      await tester.pumpAndSettle();
      expect(api.disabled, 0);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(api.disabled, 0);
      await tester.tap(find.text('Deactivate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(api.disabled, 1);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Search name or email'),
        'nobody',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();
      expect(api.search, 'nobody');
      expect(find.text('No trainers found on this page.'), findsOneWidget);
    },
  );
  testWidgets('trainer management error has a working retry', (tester) async {
    final api = TrainerAdminFake()..fail = true;
    await admin_test.pumpAdmin(
      tester,
      api,
      Scaffold(body: AdminTrainersPanel(api: api)),
    );
    expect(find.text('Service unavailable. Please retry.'), findsOneWidget);
    api.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Coach Example'), findsOneWidget);
  });
  testWidgets(
    'shared email sign-in redirects by backend trainer role without a selector',
    (tester) async {
      final repo = SwitchingAuth();
      await pumpRoutes(tester, repo);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.byKey(const Key('identifierField')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('identifierField')),
        'coach@example.test',
      );
      await tester.enterText(
        find.byKey(const Key('passwordField')),
        'test-password',
      );
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.byType(TrainerPage), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FitnessLandApp)),
      );
      container.read(routerProvider).go('/admin');
      await tester.pumpAndSettle();
      expect(find.byType(TrainerPage), findsOneWidget);
      container.read(routerProvider).go('/membership');
      await tester.pumpAndSettle();
      expect(find.byType(TrainerPage), findsOneWidget);
    },
  );
  testWidgets(
    'unverified trainer is blocked and account switches dispose trainer profile',
    (tester) async {
      final repo = SwitchingAuth()
        ..current = const AuthUser(uid: 'coach', emailVerified: false);
      await pumpRoutes(tester, repo);
      expect(find.byType(VerifyEmailPage), findsOneWidget);
      expect(find.byType(TrainerPage), findsNothing);
      repo.switchTo(const AuthUser(uid: 'coach', emailVerified: true));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('trainer-tab-3')));
      await tester.pumpAndSettle();
      expect(find.text('Coach Example'), findsOneWidget);
      repo.switchTo(const AuthUser(uid: 'other', emailVerified: true));
      await tester.pumpAndSettle();
      expect(find.text('Coach Example'), findsNothing);
      await tester.tap(find.byKey(const Key('trainer-tab-3')));
      await tester.pumpAndSettle();
      expect(find.text('Different Coach'), findsOneWidget);
      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();
      expect(find.byType(TrainerPage), findsNothing);
      expect(find.text('Different Coach'), findsNothing);
      expect(find.byKey(const Key('identifierField')), findsOneWidget);
    },
  );
  testWidgets(
    'shared email sign-in automatically opens administrator dashboard',
    (tester) async {
      final repo = SwitchingAuth()..signInUid = 'admin';
      await pumpRoutes(tester, repo);
      expect(find.byType(ChoiceChip), findsNothing);
      await tester.enterText(
        find.byKey(const Key('identifierField')),
        'admin@example.test',
      );
      await tester.enterText(
        find.byKey(const Key('passwordField')),
        'test-password',
      );
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FitnessLandApp)),
      );
      expect(
        container.read(routerProvider).routeInformationProvider.value.uri.path,
        '/admin',
      );
      expect(find.byType(TrainerPage), findsNothing);
    },
  );
  testWidgets('administrator cannot navigate into trainer shell', (
    tester,
  ) async {
    final repo = SwitchingAuth()
      ..current = const AuthUser(uid: 'admin', emailVerified: true);
    await pumpRoutes(tester, repo);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FitnessLandApp)),
    );
    container.read(routerProvider).go('/trainer');
    await tester.pumpAndSettle();
    expect(find.byType(TrainerPage), findsNothing);
    expect(
      container.read(routerProvider).routeInformationProvider.value.uri.path,
      '/admin',
    );
  });
}
