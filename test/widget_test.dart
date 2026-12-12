import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/app/app.dart';

import 'support/fake_backend.dart';

Widget _app() {
  final backend = DevFixtureBackend();
  return BeatTheScrollApp(
    auth: backend,
    profiles: backend,
    sessions: backend,
  );
}

void main() {
  testWidgets('opens on the dashboard and switches to Focus', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('First focus'), findsOneWidget);

    await tester.tap(find.text('Start a focus session'));
    await tester.pumpAndSettle();

    expect(find.text('Start 25 min session'), findsOneWidget);
    expect(find.byType(Slider), findsNWidgets(2));
  });

  testWidgets('session length is limited to 1 minute to 2 hours',
      (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();

    // Hours to the far right (2), minutes stay at 25: too long.
    final hours = find.byType(Slider).first;
    await tester.drag(hours, const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(find.text('Sessions can be up to 2 hours.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Start session')).onPressed,
      isNull,
    );

    // Both to zero: too short.
    await tester.drag(hours, const Offset(-400, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider).last, const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('Choose at least 1 minute.'), findsOneWidget);
  });

  testWidgets('daily goal must be a positive number', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '0');
    await tester.tap(find.text('Save goal'));
    await tester.pumpAndSettle();
    expect(find.text('The goal must be more than 0 minutes.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '90');
    await tester.tap(find.text('Save goal'));
    await tester.pumpAndSettle();
    expect(find.text('90 minutes of focused study'), findsOneWidget);
    expect(find.text('Daily goal set to 90 minutes.'), findsOneWidget);
  });
}
