// Shared contracts (plan section 5). Owner: Danial. Consumer: Hasanat.
//
// Danial implements these with Firebase in lib/data/firebase/. The UI only
// depends on these interfaces, so swapping the development fixture for the
// Firebase implementation is a one-line change in lib/app/app.dart.
//
// Units: seconds for sessions. Times are UTC.

/// The signed-in user, as the app needs it.
class AppUser {
  const AppUser({required this.uid, this.displayName});

  final String uid;
  final String? displayName;
}

/// users/{uid}
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.dailyGoalMinutes,
    required this.totalPoints,
  });

  final String uid;
  final String displayName;
  final int dailyGoalMinutes;

  /// Lifetime points. Written only by the trusted backend.
  final int totalPoints;
}

enum SessionStatus { active, completed, cancelled }

/// users/{uid}/sessions/{sessionId}
class FocusSession {
  const FocusSession({
    required this.id,
    required this.durationSeconds,
    required this.startedAt,
    required this.status,
    this.completedAt,
    this.runningSeconds = 0,
    this.awardedPoints = 0,
  });

  final String id;

  /// The planned length the user chose (1 minute to 2 hours).
  final int durationSeconds;
  final DateTime startedAt;
  final DateTime? completedAt;

  /// Running time the backend validated (excludes paused time).
  final int runningSeconds;
  final SessionStatus status;
  final int awardedPoints;
}

/// What a completed session earned.
class SessionAward {
  const SessionAward({required this.points, this.goalBonus = 0});

  /// One point per planned minute.
  final int points;

  /// Extra points for reaching the daily goal; 0 if not reached or already
  /// given today.
  final int goalBonus;

  int get total => points + goalBonus;
}

/// leaderboard/{uid}: public name and points.
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.uid,
    required this.displayName,
    required this.totalPoints,
  });

  final String uid;
  final String displayName;
  final int totalPoints;
}

/// The signed-in user's record, for the leaderboard screen.
class Achievements {
  const Achievements({
    required this.rank,
    required this.people,
    required this.completedSessions,
    required this.goalDays,
  });

  /// 1-based position by points.
  final int rank;

  /// How many people are on the leaderboard.
  final int people;
  final int completedSessions;

  /// Days on which the daily goal was reached.
  final int goalDays;
}

enum ActiveSessionState { running, paused }

/// users/{uid}/private/activeSession — used to reconcile after a restart.
class ActiveSession {
  const ActiveSession({
    required this.sessionId,
    required this.state,
    required this.durationSeconds,
    required this.accumulatedSeconds,
  });

  final String sessionId;
  final ActiveSessionState state;
  final int durationSeconds;

  /// Running time banked before the last pause.
  final int accumulatedSeconds;
}

abstract interface class AuthService {
  Stream<AppUser?> authStateChanges();
  Future<void> signOut();
}

abstract interface class ProfileRepository {
  Stream<UserProfile> watchProfile();

  /// [minutes] must be positive.
  Future<void> setDailyGoal(int minutes);
}

/// All methods throw on failure; the UI shows success only after they return.
abstract interface class SessionRepository {
  /// Starts a session. Fails if this user already has an active session.
  Future<String> startSession(Duration duration);

  Future<void> pauseSession(String sessionId);

  Future<void> resumeSession(String sessionId);

  /// Validates the running time and credits points exactly once, plus the
  /// daily goal bonus when this session reaches today's goal (once a day).
  /// Calling it again for a completed session returns the same award
  /// without crediting it twice.
  Future<SessionAward> completeSession(String sessionId);

  /// A cancelled session never earns points.
  Future<void> cancelSession(String sessionId);

  /// Every session for the current user, newest first.
  Stream<List<FocusSession>> watchSessions();

  /// The user's active session, if any (for reconciling after a restart).
  /// Not in the plan's contract table yet: agreed addition for Danial.
  Future<ActiveSession?> fetchActiveSession();
}

/// Points of everyone who uses the app, highest first.
abstract interface class LeaderboardRepository {
  /// Extra points for reaching the daily goal, once a day.
  static const goalBonusPoints = 1;

  Stream<List<LeaderboardEntry>> watchTop();

  /// Publishes the user's name and points if their entry is missing or out
  /// of date (completions keep it current).
  Future<void> publishMine();

  /// The user's rank and record. [points] is their current total.
  Future<Achievements> fetchAchievements(int points);
}
