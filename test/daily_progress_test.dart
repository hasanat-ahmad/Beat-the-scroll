import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/core/contracts/contracts.dart';
import 'package:hackathon/features/progress/daily_progress.dart';

FocusSession _done(int minutes, DateTime completedAt) => FocusSession(
      id: '$minutes-$completedAt',
      durationSeconds: minutes * 60,
      startedAt: completedAt.subtract(Duration(minutes: minutes)),
      completedAt: completedAt,
      status: SessionStatus.completed,
      awardedPoints: minutes,
    );

void main() {
  test('the day starts at midnight Pakistan time (19:00 UTC)', () {
    final start = DailyProgress.startOfDay(DateTime.utc(2026, 12, 12, 10));
    expect(start, DateTime.utc(2026, 12, 11, 19));
    // 20:00 UTC is already the next day in Pakistan.
    final late = DailyProgress.startOfDay(DateTime.utc(2026, 12, 12, 20));
    expect(late, DateTime.utc(2026, 12, 12, 19));
  });

  test('counts only completed sessions from today', () {
    final now = DateTime.utc(2026, 12, 12, 10); // 15:00 in Pakistan
    final p = DailyProgress.from(
      goalMinutes: 60,
      now: now,
      sessions: [
        _done(25, DateTime.utc(2026, 12, 12, 9)),
        _done(45, DateTime.utc(2026, 12, 11, 18, 59)), // yesterday in PK
        FocusSession(
          id: 'c',
          durationSeconds: 3600,
          startedAt: now,
          status: SessionStatus.cancelled,
        ),
      ],
    );
    expect(p.minutesToday, 25);
    expect(p.sessionsToday, 1);
    expect(p.minutesLeft, 35);
    expect(p.hasFirstSession, isTrue);
  });

  test('progress is capped at 100%', () {
    final now = DateTime.utc(2026, 12, 12, 10);
    final p = DailyProgress.from(
      goalMinutes: 60,
      now: now,
      sessions: [_done(60, now), _done(45, now)],
    );
    expect(p.minutesToday, 105);
    expect(p.fraction, 1);
    expect(p.goalReached, isTrue);
  });

  test('no sessions means no badge', () {
    final p = DailyProgress.from(
      goalMinutes: 60,
      now: DateTime.utc(2026, 12, 12),
      sessions: const [],
    );
    expect(p.hasFirstSession, isFalse);
    expect(p.fraction, 0);
  });
}
