// TEST ONLY. In-memory backend for unit and widget tests.
//
// An in-memory stand-in for the Firebase layer, so the focus and
// progress screens can be tested without a network. It is not
// evidence that the backend works, and nothing here is persisted.

import 'dart:async';

import 'package:hackathon/core/contracts/contracts.dart';

class DevFixtureBackend
    implements
        AuthService,
        ProfileRepository,
        SessionRepository,
        LeaderboardRepository {
  DevFixtureBackend({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  static const _uid = 'dev-user';

  /// Running time may fall short of the plan by this much (timer ticks and
  /// request latency) and still count.
  static const _tolerance = Duration(seconds: 2);

  AppUser? _user = const AppUser(uid: _uid, displayName: 'Dev user');
  UserProfile _profile = const UserProfile(
    uid: _uid,
    displayName: 'Dev user',
    dailyGoalMinutes: 60,
    totalPoints: 0,
  );
  final List<FocusSession> _sessions = [];

  /// Other people on the leaderboard.
  final List<LeaderboardEntry> others = [
    const LeaderboardEntry(uid: 'u-sara', displayName: 'Sara', totalPoints: 140),
    const LeaderboardEntry(uid: 'u-omar', displayName: 'Omar', totalPoints: 40),
  ];
  final _boardCtrl = StreamController<List<LeaderboardEntry>>.broadcast();
  _Active? _active;
  int _nextId = 1;

  final _authCtrl = StreamController<AppUser?>.broadcast();
  final _profileCtrl = StreamController<UserProfile>.broadcast();
  final _sessionsCtrl = StreamController<List<FocusSession>>.broadcast();

  // Auth -------------------------------------------------------------------

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _user;
    yield* _authCtrl.stream;
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _authCtrl.add(null);
  }

  // Profile ----------------------------------------------------------------

  @override
  Stream<UserProfile> watchProfile() async* {
    yield _profile;
    yield* _profileCtrl.stream;
  }

  @override
  Future<void> setDailyGoal(int minutes) async {
    if (minutes <= 0) throw ArgumentError.value(minutes, 'minutes');
    _profile = UserProfile(
      uid: _profile.uid,
      displayName: _profile.displayName,
      dailyGoalMinutes: minutes,
      totalPoints: _profile.totalPoints,
    );
    _profileCtrl.add(_profile);
  }

  // Sessions ---------------------------------------------------------------

  @override
  Stream<List<FocusSession>> watchSessions() async* {
    yield _snapshot();
    yield* _sessionsCtrl.stream;
  }

  @override
  Future<ActiveSession?> fetchActiveSession() async {
    final a = _active;
    if (a == null) return null;
    return ActiveSession(
      sessionId: a.id,
      state: a.resumedAt == null
          ? ActiveSessionState.paused
          : ActiveSessionState.running,
      durationSeconds: a.duration.inSeconds,
      accumulatedSeconds: a.banked.inSeconds,
    );
  }

  @override
  Future<String> startSession(Duration duration) async {
    if (duration <= Duration.zero) {
      throw ArgumentError.value(duration, 'duration');
    }
    if (_active != null) {
      throw StateError('A focus session is already active.');
    }
    final id = 'session-${_nextId++}';
    final now = _clock();
    _active = _Active(id: id, duration: duration, resumedAt: now);
    _sessions.insert(
      0,
      FocusSession(
        id: id,
        durationSeconds: duration.inSeconds,
        startedAt: now.toUtc(),
        status: SessionStatus.active,
      ),
    );
    _emitSessions();
    return id;
  }

  @override
  Future<void> pauseSession(String sessionId) async {
    final a = _requireActive(sessionId);
    final resumedAt = a.resumedAt;
    if (resumedAt == null) return; // already paused
    a.banked += _clock().difference(resumedAt);
    a.resumedAt = null;
  }

  @override
  Future<void> resumeSession(String sessionId) async {
    final a = _requireActive(sessionId);
    a.resumedAt ??= _clock();
  }

  @override
  Future<int> completeSession(String sessionId) async {
    final index = _sessions.indexWhere((s) => s.id == sessionId);
    if (index < 0) throw StateError('Unknown session.');
    final existing = _sessions[index];

    // Exactly once: a repeated request returns the original award.
    if (existing.status == SessionStatus.completed) {
      return existing.awardedPoints;
    }
    if (existing.status == SessionStatus.cancelled) {
      throw StateError('This session was cancelled and earns no points.');
    }

    final a = _requireActive(sessionId);
    final resumedAt = a.resumedAt;
    final running =
        a.banked + (resumedAt == null ? Duration.zero : _clock().difference(resumedAt));
    if (running + _tolerance < a.duration) {
      throw StateError('This session has not run for its full length yet.');
    }

    // One point per completed planned minute.
    final points = a.duration.inMinutes;
    _sessions[index] = FocusSession(
      id: existing.id,
      durationSeconds: existing.durationSeconds,
      startedAt: existing.startedAt,
      completedAt: _clock().toUtc(),
      runningSeconds: running.inSeconds,
      status: SessionStatus.completed,
      awardedPoints: points,
    );
    _active = null;
    _profile = UserProfile(
      uid: _profile.uid,
      displayName: _profile.displayName,
      dailyGoalMinutes: _profile.dailyGoalMinutes,
      totalPoints: _profile.totalPoints + points,
    );
    _emitSessions();
    _profileCtrl.add(_profile);
    _boardCtrl.add(_board());
    return points;
  }

  @override
  Future<void> cancelSession(String sessionId) async {
    final index = _sessions.indexWhere((s) => s.id == sessionId);
    if (index < 0) throw StateError('Unknown session.');
    final existing = _sessions[index];
    if (existing.status != SessionStatus.active) return;
    _sessions[index] = FocusSession(
      id: existing.id,
      durationSeconds: existing.durationSeconds,
      startedAt: existing.startedAt,
      status: SessionStatus.cancelled,
    );
    _active = null;
    _emitSessions();
  }

  // Leaderboard ------------------------------------------------------------

  @override
  Stream<List<LeaderboardEntry>> watchTop() async* {
    yield _board();
    yield* _boardCtrl.stream;
  }

  @override
  Future<void> publishMine() async {}

  @override
  Future<Achievements> fetchAchievements(int points) async {
    final board = _board();
    return Achievements(
      rank: board.where((e) => e.totalPoints > points).length + 1,
      people: board.length,
      completedSessions:
          _sessions.where((s) => s.status == SessionStatus.completed).length,
    );
  }

  List<LeaderboardEntry> _board() => [
        ...others,
        LeaderboardEntry(
          uid: _uid,
          displayName: _profile.displayName,
          totalPoints: _profile.totalPoints,
        ),
      ]..sort((a, b) => b.totalPoints.compareTo(a.totalPoints));

  // ------------------------------------------------------------------------

  _Active _requireActive(String sessionId) {
    final a = _active;
    if (a == null || a.id != sessionId) {
      throw StateError('That session is not active.');
    }
    return a;
  }

  List<FocusSession> _snapshot() => List.unmodifiable(_sessions);

  void _emitSessions() => _sessionsCtrl.add(_snapshot());
}

class _Active {
  _Active({required this.id, required this.duration, this.resumedAt});

  final String id;
  final Duration duration;
  Duration banked = Duration.zero;
  DateTime? resumedAt;
}
