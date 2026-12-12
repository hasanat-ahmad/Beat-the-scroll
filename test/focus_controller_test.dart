import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/features/focus/focus_controller.dart';
import 'package:hackathon/features/focus/focus_timer.dart';

import 'support/fake_backend.dart';

void main() {
  testWidgets('keeps the screen on only while a session runs', (tester) async {
    var clock = Duration.zero;
    final screen = <bool>[];
    final focus = FocusController(
      DevFixtureBackend(),
      monotonicClock: () => clock,
      keepScreenOn: screen.add,
    );
    await focus.init();
    expect(screen, isEmpty);

    await focus.start();
    expect(focus.phase, FocusPhase.running);
    expect(screen, [true]);

    await focus.pause();
    expect(screen, [true, false]);

    await focus.resume();
    expect(screen, [true, false, true]);

    await focus.cancel();
    expect(screen, [true, false, true, false]);

    focus.dispose();
  });
}
