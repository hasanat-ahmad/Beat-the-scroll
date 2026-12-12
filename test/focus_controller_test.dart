import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/features/focus/active_session_store.dart';
import 'package:hackathon/features/focus/focus_controller.dart';
import 'package:hackathon/features/focus/focus_timer.dart';

import 'support/fake_backend.dart';

void main() {
  late Duration mono;
  late DateTime wall;
  late DevFixtureBackend backend;
  late MemoryActiveSessionStore store;
  late List<bool> screen;

  setUp(() {
    mono = Duration.zero;
    wall = DateTime.utc(2026, 12, 12, 5);
    backend = DevFixtureBackend();
    store = MemoryActiveSessionStore();
    screen = [];
  });

  FocusController controller() => FocusController(
        backend,
        uid: 'dev-user',
        store: store,
        monotonicClock: () => mono,
        wallClock: () => wall,
        keepScreenOn: screen.add,
      );

  void advance(Duration d) {
    mono += d;
    wall = wall.add(d);
  }

  Future<int> points() async => (await backend.watchProfile().first).totalPoints;

  testWidgets('keeps the screen on only while a session runs', (tester) async {
    final focus = controller();
    await focus.init();
    expect(screen, isEmpty);

    focus.start();
    expect(focus.phase, FocusPhase.running);
    expect(screen, [true]);
    focus.pause();
    expect(screen, [true, false]);
    focus.resume();
    expect(screen, [true, false, true]);
    focus.cancel();
    expect(screen, [true, false, true, false]);
    focus.dispose();
  });

  testWidgets('works offline and uploads on reconnect', (tester) async {
    backend.offline = true;
    final focus = controller()..setMinutes(1);
    await focus.init();

    focus.start();
    advance(const Duration(minutes: 1));
    await tester.pump(const Duration(milliseconds: 300));

    expect(focus.phase, FocusPhase.completed);
    expect(focus.awardedPoints, 1);
    expect(await points(), 1); // on the phone already
    await tester.pump(FocusController.uploadGrace);
    expect(focus.waitingToUpload, isTrue);
    expect(focus.uploaded, isFalse);

    backend.goOnline();
    await tester.pump();
    expect(focus.uploaded, isTrue);
    expect(focus.waitingToUpload, isFalse);
    focus.dispose();
  });

  testWidgets('a paused session survives a restart; a running one is '
      'cancelled', (tester) async {
    final first = controller()..setMinutes(25);
    await first.init();
    first.start();
    advance(const Duration(minutes: 5));
    first.pause();
    await tester.pump();
    first.dispose();

    final second = controller();
    await second.init();
    expect(second.phase, FocusPhase.paused);
    expect(second.timer.remaining, const Duration(minutes: 20));

    second.resume();
    await tester.pump();
    second.dispose();

    final third = controller();
    await third.init();
    expect(third.phase, FocusPhase.idle);
    expect(third.notice, contains('cancelled'));
    expect(await points(), 0);
    third.dispose();
  });

  test('length stays within 1 to 120 minutes', () {
    final focus = controller();
    focus.setMinutes(0);
    expect(focus.selectedMinutes, 1);
    focus.setMinutes(500);
    expect(focus.selectedMinutes, 120);
  });
}
