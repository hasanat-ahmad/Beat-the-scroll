import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/features/focus/focus_timer.dart';

void main() {
  late Duration now;
  late FocusTimer timer;

  setUp(() {
    now = Duration.zero;
    timer = FocusTimer(() => now);
  });

  test('runs on the clock, not on ticks', () {
    timer.start(const Duration(minutes: 25));
    now = const Duration(minutes: 10);
    expect(timer.elapsed, const Duration(minutes: 10));
    expect(timer.remaining, const Duration(minutes: 15));
    expect(timer.isDue, isFalse);
  });

  test('paused time does not count', () {
    timer.start(const Duration(minutes: 25));
    now = const Duration(minutes: 5);
    timer.pause();
    now = const Duration(minutes: 50);
    expect(timer.elapsed, const Duration(minutes: 5));
    timer.resume();
    now = const Duration(minutes: 55);
    expect(timer.elapsed, const Duration(minutes: 10));
  });

  test('is due at the planned length and never runs past it', () {
    timer.start(const Duration(minutes: 25));
    now = const Duration(minutes: 30);
    expect(timer.isDue, isTrue);
    expect(timer.elapsed, const Duration(minutes: 25));
    expect(timer.fraction, 1);
    timer.markCompleting();
    timer.markCompleted();
    expect(timer.phase, FocusPhase.completed);
  });

  test('cannot complete early', () {
    timer.start(const Duration(minutes: 25));
    now = const Duration(minutes: 24);
    expect(timer.markCompleting, throwsStateError);
  });

  test('cancelled sessions can only start over', () {
    timer.start(const Duration(minutes: 25));
    timer.cancel();
    expect(timer.phase, FocusPhase.cancelled);
    expect(timer.resume, throwsStateError);
    timer.reset();
    expect(timer.phase, FocusPhase.idle);
  });

  test('restores a paused session from the backend', () {
    timer.restorePaused(
      planned: const Duration(minutes: 45),
      banked: const Duration(minutes: 20),
    );
    expect(timer.phase, FocusPhase.paused);
    expect(timer.remaining, const Duration(minutes: 25));
  });
}
