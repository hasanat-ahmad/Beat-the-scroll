import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/core/contracts/contracts.dart';
import 'support/fake_backend.dart';

// Checks the fixture honours the contract the UI relies on, so the Firebase
// implementation can be held to the same behaviour.
void main() {
  late DateTime now;
  late DevFixtureBackend backend;

  setUp(() {
    now = DateTime.utc(2026, 12, 12, 10);
    backend = DevFixtureBackend(clock: () => now);
  });

  test('credits a completed session exactly once', () async {
    final id = await backend.startSession(const Duration(minutes: 25));
    now = now.add(const Duration(minutes: 25));
    expect((await backend.completeSession(id)).points, 25);
    expect((await backend.completeSession(id)).points, 25);
    final profile = await backend.watchProfile().first;
    expect(profile.totalPoints, 25);
  });

  test('refuses to complete early, and paused time does not count', () async {
    final id = await backend.startSession(const Duration(minutes: 25));
    now = now.add(const Duration(minutes: 10));
    await backend.pauseSession(id);
    now = now.add(const Duration(hours: 1));
    expect(() => backend.completeSession(id), throwsStateError);
  });

  test('a cancelled session earns nothing', () async {
    final id = await backend.startSession(const Duration(minutes: 25));
    await backend.cancelSession(id);
    now = now.add(const Duration(minutes: 30));
    expect(() => backend.completeSession(id), throwsStateError);
    expect((await backend.watchProfile().first).totalPoints, 0);
  });

  test('allows only one active session', () async {
    await backend.startSession(const Duration(minutes: 25));
    expect(
      () => backend.startSession(const Duration(minutes: 25)),
      throwsStateError,
    );
  });

  test('reaching the daily goal adds one bonus point, once a day', () async {
    await backend.setDailyGoal(50);
    Future<SessionAward> run() async {
      final id = await backend.startSession(const Duration(minutes: 25));
      now = now.add(const Duration(minutes: 25));
      return backend.completeSession(id);
    }

    expect((await run()).goalBonus, 0); // 25 of 50
    final reached = await run(); // 50 of 50
    expect(reached.goalBonus, 1);
    expect(reached.total, 26);
    expect((await run()).goalBonus, 0); // already given today
    expect((await backend.watchProfile().first).totalPoints, 76);

    now = now.add(const Duration(days: 1));
    await run();
    expect((await run()).goalBonus, 1); // a new day
  });
}
