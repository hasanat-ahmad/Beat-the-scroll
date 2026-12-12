/// The focus timer's explicit states (plan section 2).
enum FocusPhase { idle, running, paused, completing, completed, cancelled }

/// Pure timer logic, measured on a monotonic clock.
///
/// Elapsed time is computed from the clock rather than by counting ticks, so
/// a late or skipped tick never changes the result, and changing the phone's
/// wall clock has no effect.
class FocusTimer {
  /// [now] returns monotonic time, e.g. a running `Stopwatch`'s `elapsed`.
  FocusTimer(this._now);

  final Duration Function() _now;

  FocusPhase _phase = FocusPhase.idle;
  Duration _planned = Duration.zero;
  Duration _banked = Duration.zero;
  Duration? _resumedAt;

  FocusPhase get phase => _phase;
  Duration get planned => _planned;

  /// Running time so far, never more than [planned].
  Duration get elapsed {
    var total = _banked;
    final resumedAt = _resumedAt;
    if (_phase == FocusPhase.running && resumedAt != null) {
      total += _now() - resumedAt;
    }
    return total > _planned ? _planned : total;
  }

  Duration get remaining => _planned - elapsed;

  /// 0.0 to 1.0.
  double get fraction => _planned == Duration.zero
      ? 0
      : elapsed.inMilliseconds / _planned.inMilliseconds;

  /// True once a running session has reached its planned length.
  bool get isDue => _phase == FocusPhase.running && elapsed >= _planned;

  /// A session is underway: it can be paused, resumed or cancelled.
  bool get isActive =>
      _phase == FocusPhase.running || _phase == FocusPhase.paused;

  void start(Duration planned) {
    _expect({FocusPhase.idle}, 'start');
    if (planned <= Duration.zero) {
      throw ArgumentError.value(planned, 'planned');
    }
    _planned = planned;
    _banked = Duration.zero;
    _resumedAt = _now();
    _phase = FocusPhase.running;
  }

  /// Restores a session the backend reports as paused (after a restart).
  void restorePaused({required Duration planned, required Duration banked}) {
    _expect({FocusPhase.idle}, 'restore');
    _planned = planned;
    _banked = banked > planned ? planned : banked;
    _resumedAt = null;
    _phase = FocusPhase.paused;
  }

  void pause() {
    _expect({FocusPhase.running}, 'pause');
    _banked = elapsed;
    _resumedAt = null;
    _phase = FocusPhase.paused;
  }

  void resume() {
    _expect({FocusPhase.paused}, 'resume');
    _resumedAt = _now();
    _phase = FocusPhase.running;
  }

  /// Freezes a due session while the backend confirms it.
  void markCompleting() {
    if (!isDue) throw StateError('Cannot complete before the time is up.');
    _banked = _planned;
    _resumedAt = null;
    _phase = FocusPhase.completing;
  }

  void markCompleted() {
    _expect({FocusPhase.completing}, 'complete');
    _phase = FocusPhase.completed;
  }

  void cancel() {
    _expect({FocusPhase.running, FocusPhase.paused}, 'cancel');
    _banked = elapsed;
    _resumedAt = null;
    _phase = FocusPhase.cancelled;
  }

  /// Back to idle after a finished or cancelled session.
  void reset() {
    _expect({FocusPhase.completed, FocusPhase.cancelled}, 'reset');
    _planned = Duration.zero;
    _banked = Duration.zero;
    _resumedAt = null;
    _phase = FocusPhase.idle;
  }

  void _expect(Set<FocusPhase> allowed, String action) {
    if (!allowed.contains(_phase)) {
      throw StateError('Cannot $action while ${_phase.name}.');
    }
  }
}
