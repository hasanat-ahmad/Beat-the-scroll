import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/core/contracts/contracts.dart';

import 'support/fake_backend.dart';

// Checks the in-memory backend behaves like the Firestore one (cache plus
// rules), so the screens are tested against the same contract.
void main() {
  final start = DateTime.utc(2026, 12, 12, 5);
  late DevFixtureBackend backend;

  setUp(() => backend = DevFixtureBackend());

  SessionResult session(
    String id, {
    required DateTime startedAt,
    int minutes = 25,
    bool completed = true,
    Duration? running,
  }) =>
      SessionResult(
        id: id,
        planned: Duration(minutes: minutes),
        running: running ?? Duration(minutes: minutes),
        startedAt: startedAt,
        completedAt: startedAt.add(Duration(minutes: minutes)),
        completed: completed,
      );

  Future<int> points() async => (await backend.watchProfile().first).totalPoints;

  test('a completed session counts once', () async {
    final s = session('a', startedAt: start);
    await backend.saveSession(s);
    await expectLater(backend.saveSession(s), throwsStateError);
    expect(await points(), 25);
  });

  test('offline: saved on the phone at once, uploaded on reconnect',
      () async {
    backend.offline = true;
    var uploaded = false;
    backend.saveSession(session('a', startedAt: start)).then((_) {
      uploaded = true;
    });
    backend.saveSession(
      session('b', startedAt: start.add(const Duration(minutes: 30))),
    );
    await Future<void>.delayed(Duration.zero);
    expect(await points(), 50);
    expect(await backend.watchPendingUploads().first, isTrue);
    expect(uploaded, isFalse);

    backend.goOnline();
    await Future<void>.delayed(Duration.zero);
    expect(uploaded, isTrue);
    expect(await backend.watchPendingUploads().first, isFalse);
    expect(await points(), 50);
  });

  test('an overlapping session is refused and its points removed', () async {
    await backend.saveSession(session('a', startedAt: start));
    await expectLater(
      backend.saveSession(
        session('b', startedAt: start.add(const Duration(minutes: 10))),
      ),
      throwsStateError,
    );
    expect(await points(), 25);
  });

  test('a cancelled session earns nothing', () async {
    await backend.saveSession(session(
      'a',
      startedAt: start,
      completed: false,
      running: const Duration(minutes: 5),
    ));
    expect(await points(), 0);
  });
}
