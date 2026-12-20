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

  static const _uid = 'dev-user';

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

  @override
  bool get usesPassword => true;

  @override
  Future<void> deleteAccount({String? password}) async {
    _sessions.clear();
    await signOut();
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

  /// When true, saves stay on the "phone" until [goOnline].
  bool offline = false;
  final List<(SessionResult, Completer<void>)> _queue = [];
  DateTime? _lastEnd;

  @override
  String newSessionId() => 'session-${_nextId++}';

  @override
  Stream<List<FocusSession>> watchSessions() async* {
    yield _snapshot();
    yield* _sessionsCtrl.stream;
  }

  @override
  Stream<bool> watchPendingUploads() async* {
    yield _queue.isNotEmpty;
    yield* _pendingCtrl.stream;
  }

  /// Applied on the phone at once (like Firestore's cache); uploaded now, or
  /// on [goOnline] when [offline].
  @override
  Future<void> saveSession(SessionResult r) {
    final done = Completer<void>();
    // Firestore refuses a second write to a session ID; nothing changes.
    if (_sessions.any((s) => s.id == r.id)) {
      done.completeError(StateError('Already saved.'));
      return done.future;
    }
    _applyLocally(r);
    if (offline) {
      _queue.add((r, done));
      _pendingCtrl.add(true);
    } else {
      _upload(r, done);
    }
    return done.future;
  }

  /// Uploads everything saved while offline, in order.
  void goOnline() {
    offline = false;
    for (final (r, done) in List.of(_queue)) {
      _upload(r, done);
    }
    _queue.clear();
    _pendingCtrl.add(false);
  }

  /// What the server-side rules check.
  void _upload(SessionResult r, Completer<void> done) {
    if (_uploadedIds.contains(r.id)) {
      done.completeError(StateError('Already uploaded.'));
      return;
    }
    final last = _lastEnd;
    if (r.completed) {
      if (r.running < r.planned ||
          r.completedAt.difference(r.startedAt) < r.planned ||
          (last != null && r.startedAt.isBefore(last))) {
        _revert(r);
        done.completeError(StateError('Refused.'));
        return;
      }
      _lastEnd = r.completedAt;
    }
    _uploadedIds.add(r.id);
    done.complete();
  }

  final Set<String> _uploadedIds = {};
  final _pendingCtrl = StreamController<bool>.broadcast();

  void _applyLocally(SessionResult r) {
    _sessions.removeWhere((s) => s.id == r.id);
    _sessions.insert(
      0,
      FocusSession(
        id: r.id,
        durationSeconds: r.planned.inSeconds,
        startedAt: r.startedAt,
        completedAt: r.completedAt,
        runningSeconds: r.running.inSeconds,
        status: r.completed ? SessionStatus.completed : SessionStatus.cancelled,
        awardedPoints: r.points,
      ),
    );
    _addPoints(r.points);
  }

  void _revert(SessionResult r) {
    _sessions.removeWhere((s) => s.id == r.id);
    _addPoints(-r.points);
  }

  void _addPoints(int points) {
    _profile = UserProfile(
      uid: _profile.uid,
      displayName: _profile.displayName,
      dailyGoalMinutes: _profile.dailyGoalMinutes,
      totalPoints: _profile.totalPoints + points,
    );
    _emitSessions();
    _profileCtrl.add(_profile);
    _boardCtrl.add(_board());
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

  List<FocusSession> _snapshot() => List.unmodifiable(_sessions);

  void _emitSessions() => _sessionsCtrl.add(_snapshot());
}
