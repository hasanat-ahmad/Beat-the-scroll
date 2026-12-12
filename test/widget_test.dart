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

    expect(find.text('Start 25-minute session'), findsOneWidget);
    expect(find.byType(SegmentedButton<Duration>), findsOneWidget);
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
