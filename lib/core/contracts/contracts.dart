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
  });

  /// 1-based position by points.
  final int rank;

  /// How many people are on the leaderboard.
  final int people;
  final int completedSessions;
}

/// A finished session, measured on the phone.
class SessionResult {
  const SessionResult({
    required this.id,
    required this.planned,
    required this.running,
    required this.startedAt,
    required this.completedAt,
    required this.completed,
  });

  final String id;
  final Duration planned;

  /// Time spent running, excluding pauses.
  final Duration running;

  /// Wall-clock start and end, in UTC.
  final DateTime startedAt;
  final DateTime completedAt;

  /// False for a cancelled session.
  final bool completed;

  /// One point per planned minute of a completed session; none if cancelled.
  int get points => completed ? planned.inMinutes : 0;
}

abstract interface class AuthService {
  Stream<AppUser?> authStateChanges();
  Future<void> signOut();

  /// True if the user signs in with an email and password, so deleting the
  /// account asks for the password; otherwise it asks Google again.
  bool get usesPassword;

  /// Confirms the user's identity ([password] for email accounts), then
  /// permanently deletes their data and login. Needs a connection. Throws
  /// [AccountDeletionException] with a message to show if it fails.
  Future<void> deleteAccount({String? password});
}

/// Why deleting an account failed, in words the user can act on.
class AccountDeletionException implements Exception {
  const AccountDeletionException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class ProfileRepository {
  Stream<UserProfile> watchProfile();

  /// [minutes] must be positive.
  Future<void> setDailyGoal(int minutes);
}

/// Sessions are saved offline first: [saveSession] stores a session on the
/// phone at once and uploads it when there is a connection.
abstract interface class SessionRepository {
  /// A new unique ID for a session. Works offline.
  String newSessionId();

  /// Saves [result] on the phone and queues it for upload. Returns at once;
  /// the returned future completes when the server accepts the session and
  /// fails if it is refused. Saving the same ID twice counts once.
  Future<void> saveSession(SessionResult result);

  /// Every session for the current user, newest first, including ones not
  /// uploaded yet.
  Stream<List<FocusSession>> watchSessions();

  /// True while some saved sessions are waiting to upload.
  Stream<bool> watchPendingUploads();
}

/// Points of everyone who uses the app, highest first.
abstract interface class LeaderboardRepository {
  Stream<List<LeaderboardEntry>> watchTop();

  /// Publishes the user's name and points if their entry is missing or out
  /// of date (completions keep it current).
  Future<void> publishMine();

  /// The user's rank and record. [points] is their current total.
  Future<Achievements> fetchAchievements(int points);
}
