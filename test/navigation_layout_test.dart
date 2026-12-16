import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_land/features/authentication/application/auth_providers.dart';
import 'helpers/fake_auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fitness_land/features/shell/main_shell.dart';
import 'package:fitness_land/core/theme/app_theme.dart';
import 'package:fitness_land/l10n/app_localizations.dart';

void main() {
  for (final language in ['en', 'ar']) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('all navigation labels remain accessible $language $scale', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final router = GoRouter(
          initialLocation: '/0',
          routes: [
            StatefulShellRoute.indexedStack(
              builder: (context, state, shell) =>
                  MainShell(navigationShell: shell),
              branches: [
                for (var i = 0; i < 5; i++)
                  StatefulShellBranch(
                    routes: [
                      GoRoute(
                        path: '/$i',
                        builder: (context, state) =>
                            Center(child: Text('Page $i')),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
            ],
            child: MaterialApp.router(
              routerConfig: router,
              theme: AppTheme.light,
              locale: Locale(language),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (var i = 0; i < 5; i++) {
          final destination = find.byType(NavigationDestination).at(i);
          await tester.ensureVisible(destination);
          await tester.pumpAndSettle();
          final label = find
              .descendant(of: destination, matching: find.byType(Text))
              .first;
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(of: label, matching: find.byType(RichText)).first,
          );
          final painter = TextPainter(
            text: paragraph.text,
            textDirection: paragraph.textDirection,
            textScaler: paragraph.textScaler,
          )..layout(maxWidth: paragraph.size.width);
          expect(painter.computeLineMetrics().length, 1);
          painter.dispose();
          await tester.tap(destination);
          await tester.pumpAndSettle();
          expect(find.text('Page $i'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
