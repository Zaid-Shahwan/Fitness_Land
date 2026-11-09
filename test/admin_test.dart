import 'package:fitness_land/features/admin/admin_page.dart';
import 'package:fitness_land/features/admin/member_excel_service.dart';
import 'package:fitness_land/features/admin/member_import_panel.dart';
import 'package:fitness_land/l10n/app_localizations.dart';
import 'package:fitness_land/services/firebase/admin_api_service.dart';
import 'package:fitness_land/services/firebase/firebase_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAdminApi extends Fake implements AdminApiService {
  bool? confirmedUpdates;
  List<Map<String, dynamic>> history = [];
  @override
  Future<Map<String, dynamic>> getDashboard() async => {
    'total': 1,
    'active': 1,
    'expired': 0,
    'pending': 0,
    'suspended': 0,
    'cancelled': 0,
    'recent': [],
    'expiring': [],
  };
  @override
  Future<Map<String, dynamic>> getHistory() async => {'imports': history};
  @override
  Future<Map<String, dynamic>> getMembers({
    String? cursor,
    String query = '',
    String field = 'fullName',
    String status = '',
  }) async => {'members': [], 'nextCursor': null};
  @override
  Future<Map<String, dynamic>> confirmImport(
    String id,
    bool updateExisting,
  ) async {
    confirmedUpdates = updateExisting;
    return {
      'complete': true,
      'processed': 1,
      'total': 1,
      'results': [
        {
          'row': 2,
          'membershipNumber': 'FL001',
          'email': 'member@example.com',
          'result': 'imported',
          'errors': [],
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> getReport(String id) async => {
    'rows': [
      {
        'row': 2,
        'membershipNumber': 'FL001',
        'email': 'member@example.com',
        'result': 'imported',
        'errors': [],
      },
    ],
  };
}

Future<void> pumpAdmin(
  WidgetTester tester,
  FakeAdminApi api,
  Widget child, {
  Size size = const Size(390, 844),
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [adminApiServiceProvider.overrideWithValue(api)],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('import history displays committed outcome counts', (
    tester,
  ) async {
    final api = FakeAdminApi();
    api.history = [
      {
        'id': '12345678901234567890',
        'fileName': 'members.csv',
        'createdAt': '2026-11-09T12:00:00Z',
        'status': 'completed',
        'processed': 3,
        'counts': {'total': 3},
        'resultCounts': {
          'imported': 1,
          'updated': 1,
          'skipped': 1,
          'invalid': 0,
          'failed': 0,
        },
      },
    ];
    await pumpAdmin(tester, api, const AdminPage());
    await tester.tap(find.byIcon(Icons.history));
    await tester.pumpAndSettle();
    expect(find.text('members.csv'), findsOneWidget);
    expect(find.textContaining('Imported: 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('CSV exports neutralize formula cells and escape quotes', () {
    expect(MemberExcelService.csvCell(' =1+1'), '"\' =1+1"');
    expect(MemberExcelService.csvCell('\t@SUM(A1)'), '"\'\t@SUM(A1)"');
    expect(MemberExcelService.csvCell('اسم "عضو"'), '"اسم ""عضو"""');
  });
  testWidgets('admin dashboard fits a phone and opens import tools', (
    tester,
  ) async {
    await pumpAdmin(tester, FakeAdminApi(), const AdminPage());
    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.byIcon(Icons.upload_file).last);
    await tester.pumpAndSettle();
    expect(find.text('Choose XLSX or CSV'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Arabic desktop dashboard uses RTL and rail navigation', (
    tester,
  ) async {
    await pumpAdmin(
      tester,
      FakeAdminApi(),
      const AdminPage(),
      size: const Size(1200, 900),
      locale: const Locale('ar'),
    );
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(NavigationRail))),
      TextDirection.rtl,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'import requires explicit confirmation without issuing activation codes',
    (tester) async {
      final api = FakeAdminApi();
      await pumpAdmin(
        tester,
        api,
        Scaffold(
          body: MemberImportPanel(
            api: api,
            onChanged: () {},
            initialJob: {
              'importId': '12345678901234567890',
              'counts': {'total': 1, 'create': 1, 'existing': 0, 'invalid': 0},
              'rows': [],
              'confirmed': false,
              'complete': false,
              'processed': 0,
              'updateExisting': false,
            },
          ),
        ),
      );
      expect(api.confirmedUpdates, isNull);
      final confirm = find.widgetWithText(FilledButton, 'Confirm import');
      await tester.ensureVisible(confirm);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(api.confirmedUpdates, isNull);
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
      await tester.pumpAndSettle();
      expect(api.confirmedUpdates, false);
      expect(find.text('Import complete'), findsOneWidget);
      expect(find.text('Export activation codes'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
