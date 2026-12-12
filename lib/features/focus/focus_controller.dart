import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/contracts/contracts.dart';
import 'focus_timer.dart';

/// Connects [FocusTimer] to the backend and to the app lifecycle.
///
/// Lifecycle policy (agreed): leaving the app pauses a running session, and
/// time away does not count. After a restart, a session the backend still
/// has as running is cancelled, because the time in between can't be trusted;
/// a paused one is restored. Nothing is ever awarded automatically.
class FocusController extends ChangeNotifier with WidgetsBindingObserver {
  FocusController(this._sessions, {Duration Function()? monotonicClock})
      : timer = FocusTimer(monotonicClock ?? _stopwatchClock());

  static const durations = [
    Duration(minutes: 25),
    Duration(minutes: 45),
    Duration(minutes: 60),
  ];

  final SessionRepository _sessions;
  final FocusTimer timer;

  Duration _selected = durations.first;
  String? _sessionId;
  Timer? _ticker;
  bool _busy = false;
  bool _restoring = true;
  bool _disposed = false;
  String? _error;
  String? _notice;
  int? _awardedPoints;

  Duration get selected => _selected;
  FocusPhase get phase => timer.phase;

  /// A request is in flight: buttons are disabled.
  bool get busy => _busy;

  /// Checking the backend for a session left over from a previous run.
  bool get restoring => _restoring;

  /// A failed action, phrased for the user. Cleared by the next action.
  String? get error => _error;

  /// Something the user should know that is not a failure.
  String? get notice => _notice;

  /// Points the backend confirmed for the last completed session.
  int? get awardedPoints => _awardedPoints;

  static Duration Function() _stopwatchClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// Call once after creating the controller.
  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    try {
      final active = await _sessions.fetchActiveSession();
      if (active != null) {
        _sessionId = active.sessionId;
        final planned = Duration(seconds: active.durationSeconds);
        _selected = planned;
        if (active.state == ActiveSessionState.paused) {
          timer.restorePaused(
            planned: planned,
            banked: Duration(seconds: active.accumulatedSeconds),
          );
          _notice = 'Your session is paused where you left it.';
        } else {
          await _sessions.cancelSession(active.sessionId);
          _sessionId = null;
          _notice = 'Your last session was interrupted when the app closed, '
              'so it was cancelled. It earned no points.';
        }
      }
    } catch (_) {
      _error = "Couldn't check for an unfinished session. "
          'Check your connection and try again.';
    } finally {
      _restoring = false;
      _notify();
    }
  }

  void select(Duration duration) {
    if (timer.phase != FocusPhase.idle || _busy) return;
    _selected = duration;
    _notify();
  }

  Future<void> start() async {
    if (timer.phase != FocusPhase.idle) return;
    await _run(() async {
      _sessionId = await _sessions.startSession(_selected);
      timer.start(_selected);
      _startTicker();
    }, failure: "Couldn't start the session. Check your connection and try again.");
  }

  Future<void> pause({bool leftApp = false}) async {
    final id = _sessionId;
    if (id == null || timer.phase != FocusPhase.running) return;
    // Stop the clock immediately; time away must not count even if the
    // request is slow.
    timer.pause();
    _stopTicker();
    if (leftApp) _notice = 'Paused because you left the app.';
    await _run(
      () => _sessions.pauseSession(id),
      failure: "Couldn't save the pause. Your timer is stopped; "
          'resume when you are back online.',
    );
  }

  Future<void> resume() async {
    final id = _sessionId;
    if (id == null || timer.phase != FocusPhase.paused) return;
    await _run(() async {
      await _sessions.resumeSession(id);
      timer.resume();
      _notice = null;
      _startTicker();
    }, failure: "Couldn't resume the session. Check your connection and try again.");
  }

  Future<void> cancel() async {
    final id = _sessionId;
    if (id == null || !timer.isActive) return;
    await _run(() async {
      await _sessions.cancelSession(id);
      _stopTicker();
      timer.cancel();
      _sessionId = null;
      _notice = null;
    }, failure: "Couldn't cancel the session. Check your connection and try again.");
  }

  /// Asks the backend to confirm a due session. Safe to call again after a
  /// failure: the backend credits each session once.
  Future<void> confirmCompletion() async {
    final id = _sessionId;
    // While another request is in flight, leave the timer running; the next
    // tick tries again.
    if (id == null || _busy) return;
    if (timer.phase == FocusPhase.running) {
      if (!timer.isDue) return;
      _stopTicker();
      timer.markCompleting();
    }
    if (timer.phase != FocusPhase.completing) return;
    await _run(() async {
      _awardedPoints = await _sessions.completeSession(id);
      timer.markCompleted();
      _sessionId = null;
      _notice = null;
    }, failure: "Couldn't confirm your session, so no points yet. "
        'Check your connection and try again.');
  }

  /// Back to choosing a duration after a finished or cancelled session.
  void startOver() {
    if (timer.phase != FocusPhase.completed &&
        timer.phase != FocusPhase.cancelled) {
      return;
    }
    timer.reset();
    _awardedPoints = null;
    _error = null;
    _notify();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused) &&
        timer.phase == FocusPhase.running) {
      pause(leftApp: true);
    }
  }

  Future<void> _run(
    Future<void> Function() action, {
    required String failure,
  }) async {
    if (_busy) return;
    _busy = true;
    _error = null;
    _notify();
    try {
      await action();
    } catch (_) {
      _error = failure;
    } finally {
      _busy = false;
      _notify();
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (timer.isDue) {
        confirmCompletion();
      }
      _notify();
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTicker();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
