/// Pure time helpers shared by the session repository.
///
/// Kept dependency-free so the clock-skew behaviour is unit-testable.
library;

/// Seconds elapsed between [lastResumedAt] and [now], clamped to zero.
///
/// A phone clock that runs behind the server clock would otherwise produce a
/// negative interval and corrupt the running total.
int clampedElapsedSeconds({required DateTime? lastResumedAt, required DateTime now}) {
  if (lastResumedAt == null) return 0;
  final diff = now.difference(lastResumedAt).inSeconds;
  return diff < 0 ? 0 : diff;
}
