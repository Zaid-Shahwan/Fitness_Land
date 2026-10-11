import 'package:fitness_land/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('splash leads to the shell with five destinations', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: FitnessLandApp()));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(5));
  });

  testWidgets('switching to Arabic flips the layout to RTL', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: FitnessLandApp()));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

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
