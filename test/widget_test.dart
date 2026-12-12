import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/app/app.dart';
import 'package:hackathon/features/focus/timer_dial.dart';

import 'support/fake_backend.dart';

/// A Pixel 7a-sized screen, so the layout is tested as it is used.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

/// The tab bar entry, not a page heading with the same word.
Finder _tab(String label) => find.descendant(
      of: find.byKey(const ValueKey('tab-bar')),
      matching: find.text(label),
    );

Widget _app() {
  final backend = DevFixtureBackend();
  return BeatTheScrollApp(
    auth: backend,
    profiles: backend,
    sessions: backend,
    leaderboard: backend,
  );
}

void main() {
  testWidgets('opens on the dashboard and switches to Focus', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('Today'), findsNWidgets(2)); // heading and tab
    expect(find.text('First focus badge'), findsOneWidget);
    expect(find.text('of 60 minutes'), findsOneWidget);

    await tester.tap(find.text('Start focusing'));
    await tester.pumpAndSettle();

    expect(find.text('Start 25 min session'), findsOneWidget);
    expect(find.byType(Slider), findsNWidgets(2));
    expect(find.byType(TimerDial), findsOneWidget);
  });

  testWidgets('session length is limited to 1 minute to 2 hours',
      (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(_tab('Focus'));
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
    _phone(tester);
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
    expect(find.text('of 90 minutes'), findsOneWidget);
    expect(find.text('Daily goal set to 90 minutes.'), findsOneWidget);
  });

  testWidgets('leaderboard lists everyone by points with the user marked',
      (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('See ranks'));
    await tester.pumpAndSettle();

    expect(find.text('Your record'), findsOneWidget);
    expect(find.text('#3'), findsOneWidget);
    expect(find.text('of 3 people'), findsOneWidget);
    expect(find.text('Sara'), findsOneWidget);
    expect(find.text('Dev user (you)'), findsOneWidget);
  });
}
