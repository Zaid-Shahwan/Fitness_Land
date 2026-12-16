import 'dart:io';
import 'package:fitness_land/features/training/workout_log_widgets.dart';
import 'package:fitness_land/features/training/equipment_selection.dart';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:fitness_land/features/trainer/trainer_page.dart';
import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'package:fitness_land/features/authentication/domain/auth_user.dart';
import 'helpers/fake_auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_land/core/theme/app_theme.dart';
import 'package:fitness_land/l10n/app_localizations.dart';
import 'package:fitness_land/services/firebase/firebase_providers.dart';
import 'package:fitness_land/services/firebase/admin_api_service.dart';
import 'package:fitness_land/features/training/training_library_page.dart';
import 'package:fitness_land/features/training/training_editor.dart';
import 'admin_test.dart' as admin;
import 'package:fitness_land/features/training/domain/training_models.dart';

class TrainingFake extends admin.FakeAdminApi {
  int requests = 0, writes = 0;
  bool fail = false;
  List<String> equipmentOptions = [];
  Map<String, dynamic>? saved;
  final catalog =
      (jsonDecode(
                File(
                  'backend/data/training/exercise-catalog.v2.json',
                ).readAsStringSync(),
              )
              as Map)['exercises']
          as List;
  final eligibility =
      (jsonDecode(
                File(
                  'backend/data/training/trainer-eligibility.v1.json',
                ).readAsStringSync(),
              )
              as Map)['associations']
          as List;
  final template = Map<String, dynamic>.from(
    jsonDecode(
          File(
            'backend/data/training/default-template.v1.json',
          ).readAsStringSync(),
        )
        as Map,
  );
  @override
  Future<Map<String, dynamic>> trainingRequest(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    requests++;
    if (path == 'workflow/dashboard') {
      return {
        'members': 0,
        'active': 0,
        'awaiting': 0,
        'completed': 0,
        'activity': [],
      };
    }
    if (path == 'workflow/members') return {'items': [], 'nextCursor': null};
    if (fail) throw const AdminApiException('service_unavailable');
    if (method != 'GET') {
      writes++;
      saved = body;
      return {'revision': 2};
    }
    if (path == 'templates/gym-plan-default') {
      return {...template, 'publicationStatus': 'draft'};
    }
    if (path.startsWith('exercises/')) {
      return Map<String, dynamic>.from({
        ...catalog.firstWhere((e) => e['id'] == path.split('/')[1]),
        'equipmentOptions': equipmentOptions,
      });
    }
    return {
      'items': catalog
          .where(
            (e) => eligibility.any(
              (a) => a['exerciseId'] == e['id'] && a['status'] == 'supported',
            ),
          )
          .map(
            (e) => {
              ...e,
              'trainerEligible': true,
              'gymCategory': eligibility.firstWhere(
                (a) => a['exerciseId'] == e['id'] && a['status'] == 'supported',
              )['category'],
            },
          )
          .where(
            (e) =>
                (query?['q'] ?? '').isEmpty ||
                e['name']['en'].toString().toLowerCase().contains(
                  query!['q']!.toLowerCase(),
                ),
          )
          .take(8)
          .toList(),
      'nextCursor': null,
    };
  }
}

Future<void> pump(
  WidgetTester tester,
  TrainingFake api,
  Widget child, {
  String locale = 'en',
  bool dark = false,
  double scale = 1,
}) async {
  tester.view.physicalSize = const Size(320, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [adminApiServiceProvider.overrideWithValue(api)],
      child: MaterialApp(
        locale: Locale(locale),
        theme: const bool.fromEnvironment('CAPTURE_UI')
            ? (dark ? AppTheme.dark : AppTheme.light).copyWith(
                textTheme: (dark ? AppTheme.dark : AppTheme.light).textTheme
                    .apply(fontFamily: 'PreviewSans'),
              )
            : dark
            ? AppTheme.dark
            : AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> reveal(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
    await tester.dragFrom(const Offset(4, 650), const Offset(0, -450));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(finder);
}

void main() {
  testWidgets('multiple day groups survive saving a template revision', (
    tester,
  ) async {
    final api = TrainingFake();
    final record = copyRecord(api.template)..['id'] = 'personal-template';
    await pump(tester, api, TrainingEditor(kind: 'templates', record: record));
    await reveal(tester, find.byType(DayMuscleSelection).first);
    final groupWidget = tester.widget<DayMuscleSelection>(
      find.byType(DayMuscleSelection).first,
    );
    groupWidget.onChanged(['chest', 'back']);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<DayMuscleSelection>(find.byType(DayMuscleSelection).first)
          .selected,
      ['chest', 'back'],
    );
    await reveal(tester, find.text('Save new revision'));
    await tester.tap(find.text('Save new revision'));
    await tester.pumpAndSettle();
    expect(api.saved!['days'][0]['muscleGroups'], ['chest', 'back']);
    expect(api.saved!['days'][0]['entries'].length, 5);
  });

  for (final locale in ['en', 'ar']) {
    testWidgets('log wraps per-set counts and multi-select groups in $locale', (
      tester,
    ) async {
      var groups = <String>[];
      await pump(
        tester,
        TrainingFake(),
        StatefulBuilder(
          builder: (context, update) => SingleChildScrollView(
            child: Column(
              children: [
                DayMuscleSelection(
                  selected: groups,
                  onChanged: (v) => update(() => groups = v),
                ),
                const PrescriptionSummary(
                  row: {
                    'sets': 4,
                    'reps': {
                      'kind': 'perSet',
                      'sequence': [6, 8, 10, 12],
                    },
                  },
                ),
              ],
            ),
          ),
        ),
        locale: locale,
        dark: locale == 'ar',
        scale: 2,
      );
      await tester.tap(
        find.widgetWithText(FilterChip, locale == 'ar' ? 'صدر' : 'Chest'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilterChip, locale == 'ar' ? 'ظهر' : 'Back'),
      );
      await tester.pumpAndSettle();
      expect(groups, ['chest', 'back']);
      expect(
        find.text(locale == 'ar' ? 'جولة 4: 12 عدّات' : 'Set 4: 12 reps'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('library hides free-text creation and unrelated records', (
    tester,
  ) async {
    final api = TrainingFake();
    await pump(tester, api, const TrainingLibraryPage(kind: 'exercises'));
    expect(find.text('Create exercise'), findsNothing);
    expect(find.text('Push-up'), findsNothing);
    expect(find.byType(Card), findsWidgets);
  });
  testWidgets(
    'equipment picker offers only verified IDs and auto-selects a single option',
    (tester) async {
      final api = TrainingFake()..equipmentOptions = ['46'];
      List<String> selected = [];
      await pump(
        tester,
        api,
        EquipmentSelection(
          exerciseIds: const ['deadlift'],
          selected: const [],
          onChanged: (v) => selected = v,
        ),
      );
      expect(selected, ['46']);
      expect(find.byType(TextFormField), findsNothing);
      api.equipmentOptions = ['1', '48'];
      await pump(
        tester,
        api,
        EquipmentSelection(
          key: const ValueKey('multiple'),
          exerciseIds: const ['deadlift'],
          selected: const [],
          onChanged: (v) => selected = v,
        ),
      );
      final dropdown = tester.widget<DropdownButtonFormField<String>>(
        find.byType(DropdownButtonFormField<String>),
      );
      expect(dropdown, isNotNull);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      expect(find.text('#1'), findsWidgets);
      expect(find.text('#48'), findsWidgets);
      expect(find.text('#999'), findsNothing);
    },
  );
  testWidgets(
    'source repetition preset keeps mismatched set count for explicit review',
    (tester) async {
      final api = TrainingFake();
      final row = Map<String, dynamic>.from(
        api.template['days'][0]['entries'][0],
      );
      await pump(tester, api, PrescriptionEditor(row: row));
      final preset = find.text('Source repetition preset');
      await reveal(tester, preset);
      await tester.tap(preset);
      await tester.pumpAndSettle();
      await tester.tap(find.text('10×12×15').last);
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Apply to draft'));
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Apply to draft'),
      );
      expect(button.onPressed, isNull);
      expect(row['sets'], 4);
    },
  );

  test('expanded catalog remains compatible with Phase 1 typed contracts', () {
    final api = TrainingFake();
    expect(
      api.catalog
          .map((e) => TrainingExercise.fromJson(Map<String, dynamic>.from(e)))
          .toList()
          .length,
      96,
    );
  });
  testWidgets(
    'four trainer tabs retain member searches without repeating requests',
    (tester) async {
      final api = TrainingFake();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            adminApiServiceProvider.overrideWithValue(api),
            authRepositoryProvider.overrideWithValue(
              FakeAuthRepository(
                initialUser: const AuthUser(
                  uid: 'trainer',
                  emailVerified: true,
                ),
              ),
            ),
            trainerProfileProvider('trainer').overrideWith(
              (ref) async => {
                'fullName': 'Local Coach',
                'email': 'local@example.test',
                'status': 'active',
              },
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const TrainerPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(api.requests, 1);
      expect(find.byKey(const Key('trainer-tab-4')), findsNothing);
      expect(find.byKey(const Key('trainer-tab-5')), findsNothing);
      await tester.tap(find.byKey(const Key('trainer-tab-1')));
      await tester.pumpAndSettle();
      expect(api.requests, 2);
      await tester.enterText(find.byType(TextField).first, 'Member');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(api.requests, 3);
      await tester.tap(find.byKey(const Key('trainer-tab-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('trainer-tab-1')));
      await tester.pumpAndSettle();
      expect(api.requests, 3);
      expect(find.text('Member'), findsOneWidget);
    },
  );
  if (const bool.fromEnvironment('CAPTURE_UI')) {
    for (final locale in ['en', 'ar']) {
      testWidgets('capture local library preview $locale', (tester) async {
        final font = FontLoader('PreviewSans')
          ..addFont(
            Future.value(
              ByteData.sublistView(
                File('C:/Windows/Fonts/arial.ttf').readAsBytesSync(),
              ),
            ),
          );
        await font.load();
        final roboto = FontLoader('Roboto')
          ..addFont(
            Future.value(
              ByteData.sublistView(
                File('C:/Windows/Fonts/arial.ttf').readAsBytesSync(),
              ),
            ),
          );
        await roboto.load();
        final icons = FontLoader('MaterialIcons')
          ..addFont(
            Future.value(
              ByteData.sublistView(
                File(
                  'C:/flutter_sdks/flutter_windows_3.38.5-stable/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
                ).readAsBytesSync(),
              ),
            ),
          );
        await icons.load();
        final boundary = GlobalKey();
        await pump(
          tester,
          TrainingFake(),
          RepaintBoundary(
            key: boundary,
            child: ColoredBox(
              color: locale == 'ar'
                  ? AppTheme.dark.colorScheme.surface
                  : AppTheme.light.colorScheme.surface,
              child: const TrainingLibraryPage(kind: 'exercises'),
            ),
          ),
          locale: locale,
          dark: locale == 'ar',
        );
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final directory = Directory('docs/training/screenshots')
            ..createSync(recursive: true);
          File(
            '${directory.path}/library-$locale.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      });
    }
  }
  for (final locale in ['en', 'ar']) {
    for (final dark in [false, true]) {
      testWidgets(
        'library $locale dark=$dark supports narrow screen large text and reduced motion',
        (tester) async {
          final api = TrainingFake();
          await pump(
            tester,
            api,
            const TrainingLibraryPage(kind: 'exercises'),
            locale: locale,
            dark: dark,
            scale: 2,
          );
          expect(tester.takeException(), isNull);
          expect(api.requests, 1);
          expect(
            Directionality.of(tester.element(find.byType(TrainingLibraryPage))),
            locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          await tester.drag(find.byType(ListView).first, const Offset(0, -450));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(api.requests, 1);
        },
      );
    }
  }
  testWidgets(
    'loaded exercise searches stay local and explicit refresh supports retry',
    (tester) async {
      final api = TrainingFake();
      final key = GlobalKey<TrainingLibraryPageState>();
      await pump(tester, api, TrainingLibraryPage(key: key, kind: 'exercises'));
      await tester.enterText(find.byType(TextField).first, 'c');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byType(TextField).first, 'cu');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byType(TextField).first, 'curl');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(api.requests, 1);
      api.fail = true;
      await key.currentState!.refresh();

      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Retry'),
        150,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      api.fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsNothing);
      expect(api.requests, 3);
    },
  );
  testWidgets(
    'official template preview uses source image and retains 25 internal placements',
    (tester) async {
      final api = TrainingFake();
      await pump(
        tester,
        api,
        const TrainingDetailPage(kind: 'templates', id: 'gym-plan-default'),
      );
      expect(find.text('GYM PLAN'), findsOneWidget);
      final widgets = tester
          .widgetList<Text>(find.byType(Text, skipOffstage: false))
          .map((w) => w.data ?? '')
          .join('\n');
      expect(widgets, isNot(contains('8 weeks')));
      expect(widgets, isNot(contains('Warm up properly')));
      expect(find.byType(Image), findsOneWidget);
      expect(
        (tester.widget<Image>(find.byType(Image)).image as AssetImage)
            .assetName,
        'assets/workouts/gym-plan-original.jpg',
      );
      expect(
        (api.template['days'] as List)
            .expand((d) => d['entries'] as List)
            .length,
        25,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'exercise editor saves new revision and preserves inactive history',
    (tester) async {
      final api = TrainingFake();
      final record = Map<String, dynamic>.from(api.catalog.first);
      await pump(
        tester,
        api,
        TrainingEditor(kind: 'exercises', record: record),
      );
      await reveal(tester, find.byType(SwitchListTile));
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Save new revision'));
      await tester.tap(find.text('Save new revision'));
      await tester.pumpAndSettle();
      expect(api.writes, 1);
      expect(api.saved!['expectedRevision'], 1);
      expect(api.saved!['active'], false);
      expect(record['active'], true);
    },
  );
}
