import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/data/firebase/session_time.dart';
import 'package:hackathon/data/models/study_session.dart';

void main() {
  group('clampedElapsedSeconds', () {
    final resumed = DateTime(2026, 12, 12, 10, 0, 0);

    test('returns 0 when never resumed', () {
      expect(
        clampedElapsedSeconds(lastResumedAt: null, now: resumed),
        0,
      );
    });

    test('counts the interval with a normal clock', () {
      expect(
        clampedElapsedSeconds(
          lastResumedAt: resumed,
          now: resumed.add(const Duration(minutes: 5)),
        ),
        300,
      );
    });

    test('clamps to 0 when the phone clock runs behind the server', () {
      // Phone clock 10 minutes slow: now is before the server timestamp.
      expect(
        clampedElapsedSeconds(
          lastResumedAt: resumed,
          now: resumed.subtract(const Duration(minutes: 10)),
        ),
        0,
      );
    });

    test('ignores sub-second differences', () {
      expect(
        clampedElapsedSeconds(
          lastResumedAt: resumed,
          now: resumed.add(const Duration(milliseconds: 900)),
        ),
        0,
      );
    });
  });

  group('sessionStatusFrom', () {
    test('maps known statuses', () {
      expect(sessionStatusFrom('paused'), SessionStatus.paused);
      expect(sessionStatusFrom('completed'), SessionStatus.completed);
      expect(sessionStatusFrom('cancelled'), SessionStatus.cancelled);
      expect(sessionStatusFrom('running'), SessionStatus.running);
    });

    test('defaults to running for null or unknown values', () {
      expect(sessionStatusFrom(null), SessionStatus.running);
      expect(sessionStatusFrom('weird'), SessionStatus.running);
    });
  });
}
