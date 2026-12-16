import 'package:fitness_land/core/settings/settings_controller.dart';
import 'package:fitness_land/features/authentication/data/member_auth_api.dart';
import 'package:fitness_land/features/profile/member_account_panel.dart';
import 'package:fitness_land/services/firebase/firebase_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AccountApi extends Fake implements MemberAuthApi {
  bool renewals = true;
  @override
  Future<Map<String, dynamic>> account() async => {
    'preferredName': 'Sam',
    'preferences': {
      'renewals': renewals,
      'announcements': true,
      'reminders': true,
      'privateGreeting': false,
    },
    'notices': [
      if (renewals) {'kind': 'renewed', 'days': 30},
      {'kind': 'password_changed'},
    ],
  };
  @override
  Future<Map<String, dynamic>> updateAccount(Map<String, dynamic> patch) async {
    renewals = patch['renewals'] as bool;
    return {'saved': true};
  }
}

void main() {
  test('theme and language restore in a fresh settings controller', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    ProviderContainer open() => ProviderContainer(
      overrides: [localSettingsProvider.overrideWithValue(preferences)],
    );
    final first = open();
    first.read(settingsProvider.notifier).setLocale(const Locale('ar'));
    first.read(settingsProvider.notifier).setThemeMode(ThemeMode.dark);
    first.dispose();
    final second = open();
    addTearDown(second.dispose);
    expect(second.read(settingsProvider).locale?.languageCode, 'ar');
    expect(second.read(settingsProvider).themeMode, ThemeMode.dark);
  });
  testWidgets(
    'turning off renewal notices preserves account security notices',
    (tester) async {
      final api = _AccountApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [memberAuthApiProvider.overrideWithValue(api)],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MemberAccountPanel(membershipNumber: '7'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Account and notifications'));
      await tester.pumpAndSettle();
      expect(find.text('Membership renewed for 30 days.'), findsOneWidget);
      final toggle = find.text('Renewal notices in my inbox');
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(api.renewals, false);
      expect(find.text('Membership renewed for 30 days.'), findsNothing);
      expect(find.text('Your password was changed.'), findsOneWidget);
    },
  );
}
