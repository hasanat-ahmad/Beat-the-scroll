import '../../core/contracts/contracts.dart';

/// Today's progress, computed from completed sessions only (plan section 5).
class DailyProgress {
  const DailyProgress({
    required this.minutesToday,
    required this.sessionsToday,
    required this.goalMinutes,
    required this.hasFirstSession,
  });

  /// Pakistan Standard Time, UTC+5, no daylight saving: the day boundary
  /// agreed for the demo.
  static const dayOffset = Duration(hours: 5);

  final int minutesToday;
  final int sessionsToday;
  final int goalMinutes;

  /// Milestone badge: at least one completed session, ever.
  final bool hasFirstSession;

  /// 0.0 to 1.0, capped at 1.
  double get fraction {
    if (goalMinutes <= 0) return 0;
    final f = minutesToday / goalMinutes;
    return f > 1 ? 1 : f;
  }

  bool get goalReached => goalMinutes > 0 && minutesToday >= goalMinutes;

  int get minutesLeft =>
      goalReached ? 0 : goalMinutes - minutesToday;

  /// Start of the local day containing [now], as a UTC instant.
  static DateTime startOfDay(DateTime now) {
    final local = now.toUtc().add(dayOffset);
    return DateTime.utc(local.year, local.month, local.day).subtract(dayOffset);
  }

  factory DailyProgress.from({
    required List<FocusSession> sessions,
    required int goalMinutes,
    required DateTime now,
  }) {
    final dayStart = startOfDay(now);
    final dayEnd = dayStart.add(const Duration(days: 1));
    var seconds = 0;
    var count = 0;
    var any = false;
    for (final s in sessions) {
      if (s.status != SessionStatus.completed) continue;
      any = true;
      final at = s.completedAt?.toUtc();
      if (at == null || at.isBefore(dayStart) || !at.isBefore(dayEnd)) {
        continue;
      }
      seconds += s.durationSeconds;
      count++;
    }
    return DailyProgress(
      minutesToday: seconds ~/ 60,
      sessionsToday: count,
      goalMinutes: goalMinutes,
      hasFirstSession: any,
    );
  }

  /// One plain line about where the user stands today.
  String get motivation {
    if (goalReached) {
      return "Today's goal is done. Anything more is extra.";
    }
    if (minutesToday == 0) {
      return 'Nothing logged yet today. One 25-minute session is a good start.';
    }
    return '$minutesLeft ${minutesLeft == 1 ? 'minute' : 'minutes'} '
        "left to reach today's goal and its bonus point.";
  }
}
