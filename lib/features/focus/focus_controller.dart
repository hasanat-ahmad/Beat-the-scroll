import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/contracts/contracts.dart';
import 'active_session_store.dart';
import 'focus_timer.dart';

/// Runs focus sessions on the phone and saves them when they end.
///
/// Works offline: starting, pausing and resuming need no connection, and a
/// finished session is saved on the phone and uploaded when the phone is
/// online.
///
/// Lifecycle policy (agreed): leaving the app pauses a running session, and
/// time away does not count. After a restart, a session that was running is
/// cancelled, because the time in between can't be trusted; a paused one is
/// restored. Nothing is ever awarded automatically.
///
/// While a session runs the screen is kept on, so the phone's screen timeout
/// does not lock it and pause the session.
class FocusController extends ChangeNotifier with WidgetsBindingObserver {
  FocusController(
    this._sessions, {
    required String uid,
    ActiveSessionStore store = const PrefsActiveSessionStore(),
    Duration Function()? monotonicClock,
    DateTime Function()? wallClock,
    void Function(bool on)? keepScreenOn,
  })  : _uid = uid,
        _store = store,
        timer = FocusTimer(monotonicClock ?? _stopwatchClock()),
        _wallClock = wallClock ?? DateTime.now,
        _keepScreenOn = keepScreenOn ?? _wakelock;

  /// Session length limits. The backend accepts 1 minute to 2 hours.
  static const minMinutes = 1;
  static const maxMinutes = 120;
  static const defaultMinutes = 25;

  /// After this long without the server's confirmation, the result says the
  /// session is saved on the phone and waiting to upload.
  static const uploadGrace = Duration(seconds: 2);

  final SessionRepository _sessions;
  final String _uid;
  final ActiveSessionStore _store;
  final DateTime Function() _wallClock;
  final FocusTimer timer;
  final void Function(bool on) _keepScreenOn;

  int _minutes = defaultMinutes;
  String? _sessionId;
  DateTime? _startedAt;
  Timer? _ticker;
  Timer? _graceTimer;
  bool _restoring = true;
  bool _disposed = false;
  bool _screenOn = false;
  int _lastShownSecond = -1;
  String? _error;
  String? _notice;
  int? _awardedPoints;
  bool _uploaded = false;
  bool _waitingToUpload = false;

  /// The chosen session length.
  int get selectedMinutes => _minutes;
  Duration get selected => Duration(minutes: _minutes);
  FocusPhase get phase => timer.phase;

  /// Restoring a session left over from a previous run.
  bool get restoring => _restoring;

  /// A failure, phrased for the user. Cleared by the next action.
  String? get error => _error;

  /// Something the user should know that is not a failure.
  String? get notice => _notice;

  /// Points earned by the last completed session.
  int? get awardedPoints => _awardedPoints;

  /// The server has accepted the last completed session.
  bool get uploaded => _uploaded;

  /// The last completed session is saved on the phone and has not reached
  /// the server yet (shown after [uploadGrace]).
  bool get waitingToUpload => _waitingToUpload;

  static void _wakelock(bool on) {
    // Best effort: without it the session still works, the screen may just
    // turn off and pause it.
    WakelockPlus.toggle(enable: on).catchError((Object _) {});
  }

  static Duration Function() _stopwatchClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// Call once after creating the controller.
  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    try {
      final saved = await _store.load(_uid);
      if (saved != null) {
        if (saved.paused) {
          _sessionId = saved.id;
          _startedAt = saved.startedAt;
          _minutes = saved.planned.inMinutes;
          timer.restorePaused(planned: saved.planned, banked: saved.banked);
          _notice = 'Your session is paused where you left it.';
        } else {
          _save(_result(saved.id, saved.planned, saved.banked,
              saved.startedAt, completed: false));
          await _store.clear(_uid);
          _notice = 'Your last session was interrupted when the app closed, '
              'so it was cancelled. It earned no points.';
        }
      }
    } catch (_) {
      // Nothing saved, or storage unavailable: start fresh.
    } finally {
      _restoring = false;
      _notify();
    }
  }

  /// Sets the session length, kept within 1 minute to 2 hours.
  void setMinutes(int minutes) {
    if (timer.phase != FocusPhase.idle) return;
    _minutes = minutes.clamp(minMinutes, maxMinutes);
    _notify();
  }

  void start() {
    if (timer.phase != FocusPhase.idle) return;
    _error = null;
    _notice = null;
    _sessionId = _sessions.newSessionId();
    _startedAt = _wallClock().toUtc();
    timer.start(selected);
    _persist();
    _startTicker();
    _notify();
  }

  void pause({bool leftApp = false}) {
    if (timer.phase != FocusPhase.running) return;
    timer.pause();
    _stopTicker();
    _notice = leftApp ? 'Paused because you left the app.' : null;
    _persist();
    _notify();
  }

  void resume() {
    if (timer.phase != FocusPhase.paused) return;
    timer.resume();
    _notice = null;
    _persist();
    _startTicker();
    _notify();
  }

  void cancel() {
    final id = _sessionId;
    final startedAt = _startedAt;
    if (id == null || startedAt == null || !timer.isActive) return;
    _stopTicker();
    timer.cancel();
    _save(_result(id, timer.planned, timer.elapsed, startedAt,
        completed: false));
    _notice = null;
    _finish();
  }

  void _complete() {
    final id = _sessionId;
    final startedAt = _startedAt;
    if (id == null || startedAt == null || !timer.isDue) return;
    _stopTicker();
    timer.markCompleting();
    final result = _result(id, timer.planned, timer.planned, startedAt,
        completed: true);
    _awardedPoints = result.points;
    _uploaded = false;
    _waitingToUpload = false;
    _graceTimer?.cancel();
    _graceTimer = Timer(uploadGrace, () {
      if (!_uploaded) {
        _waitingToUpload = true;
        _notify();
      }
    });
    _save(result, onUploaded: () {
      _uploaded = true;
      _waitingToUpload = false;
      _graceTimer?.cancel();
    });
    timer.markCompleted();
    _finish();
  }

  /// Back to choosing a length after a finished or cancelled session.
  void startOver() {
    if (timer.phase != FocusPhase.completed &&
        timer.phase != FocusPhase.cancelled) {
      return;
    }
    timer.reset();
    _awardedPoints = null;
    _uploaded = false;
    _waitingToUpload = false;
    _graceTimer?.cancel();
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

  SessionResult _result(
    String id,
    Duration planned,
    Duration running,
    DateTime startedAt, {
    required bool completed,
  }) {
    // A session ends no earlier than its start plus its running time, even
    // if the phone's clock was moved back meanwhile.
    var end = _wallClock().toUtc();
    final earliest = startedAt.add(running);
    if (end.isBefore(earliest)) end = earliest;
    return SessionResult(
      id: id,
      planned: planned,
      running: running,
      startedAt: startedAt,
      completedAt: end,
      completed: completed,
    );
  }

  /// Saves on the phone now; the upload happens whenever there's a
  /// connection.
  void _save(SessionResult result, {VoidCallback? onUploaded}) {
    Future<void> upload;
    try {
      upload = _sessions.saveSession(result);
    } catch (_) {
      _error = "Couldn't save the session on this phone.";
      return;
    }
    upload.then((_) {
      onUploaded?.call();
      _notify();
    }, onError: (Object _) {
      if (result.completed) {
        _error = 'The server refused this session, so its points were '
            'not added.';
        _notify();
      }
    });
  }

  void _persist() {
    final id = _sessionId;
    final startedAt = _startedAt;
    if (id == null || startedAt == null) return;
    _store
        .save(
          _uid,
          SavedActiveSession(
            id: id,
            planned: timer.planned,
            banked: timer.elapsed,
            startedAt: startedAt,
            paused: timer.phase == FocusPhase.paused,
          ),
        )
        .catchError((Object _) {});
  }

  void _finish() {
    _sessionId = null;
    _startedAt = null;
    _store.clear(_uid).catchError((Object _) {});
    _notify();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (timer.isDue) {
        _complete();
        return;
      }
      // The display shows whole seconds: rebuild only when one passes.
      final second = timer.remaining.inSeconds;
      if (second != _lastShownSecond) {
        _lastShownSecond = second;
        _notify();
      }
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _notify() {
    if (_disposed) return;
    final on = timer.phase == FocusPhase.running;
    if (on != _screenOn) {
      _screenOn = on;
      _keepScreenOn(on);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTicker();
    _graceTimer?.cancel();
    if (_screenOn) _keepScreenOn(false);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
