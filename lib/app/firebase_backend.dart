// Integration layer: adapts Danial's Firebase repositories (lib/data/firebase)
// to the interfaces the screens use (lib/core/contracts), and to Haseeb's
// favourites hook on the places screens.

import '../core/contracts/contracts.dart';
import '../core/models/place.dart';
import '../data/firebase/auth_repository.dart';
import '../data/firebase/favourites_repository.dart';
import '../data/firebase/leaderboard_repository.dart' as fb;
import '../data/firebase/session_repository.dart' as fb;
import '../data/firebase/user_repository.dart';
import '../data/models/favourite_place.dart';
import '../data/models/study_session.dart' as fb;
import '../features/places/place_details_screen.dart';

class FirebaseAuthService implements AuthService {
  const FirebaseAuthService();

  @override
  Stream<AppUser?> authStateChanges() =>
      AuthRepository.instance.authStateChanges().map(
            (user) => user == null
                ? null
                : AppUser(uid: user.uid, displayName: user.displayName),
          );

  @override
  Future<void> signOut() => AuthRepository.instance.signOut();
}

class FirebaseProfileRepository implements ProfileRepository {
  const FirebaseProfileRepository();

  /// Waits until the profile document exists (it is created on first
  /// sign-in), so the dashboard shows loading rather than a blank profile.
  @override
  Stream<UserProfile> watchProfile() => UserRepository.instance
      .watchProfile()
      .where((p) => p != null)
      .map(
        (p) => UserProfile(
          uid: p!.uid,
          displayName: p.displayName,
          dailyGoalMinutes: p.dailyGoalMinutes,
          totalPoints: p.totalPoints,
        ),
      );

  @override
  Future<void> setDailyGoal(int minutes) =>
      UserRepository.instance.setDailyGoal(minutes);
}

class FirebaseSessionRepository implements SessionRepository {
  const FirebaseSessionRepository();

  fb.SessionRepository get _repo => fb.SessionRepository.instance;

  @override
  Future<String> startSession(Duration duration) =>
      _repo.beginSession(duration.inSeconds);

  @override
  Future<void> pauseSession(String sessionId) => _repo.markPaused(sessionId);

  @override
  Future<void> resumeSession(String sessionId) => _repo.markResumed(sessionId);

  /// Danial's completion is idempotent: a repeat returns the stored award.
  @override
  Future<SessionAward> completeSession(String sessionId) async {
    final award = await _repo.completeWithAward(sessionId);
    return SessionAward(points: award.points, goalBonus: award.goalBonus);
  }

  @override
  Future<void> cancelSession(String sessionId) =>
      _repo.cancelSession(sessionId);

  @override
  Stream<List<FocusSession>> watchSessions() =>
      _repo.watchSessions().map((list) => list.map(_toFocusSession).toList());

  @override
  Future<ActiveSession?> fetchActiveSession() async {
    final active = await _repo.getActiveSession();
    if (active == null) return null;

    final sessions = await _repo.watchSessions().first;
    final matches = sessions.where((s) => s.id == active.sessionId);
    final session = matches.isEmpty ? null : matches.first;
    if (session == null || session.isFinished) {
      // Stale marker left behind: let the backend clean it up.
      await _repo.reconcileOnStartup();
      return null;
    }
    return ActiveSession(
      sessionId: active.sessionId,
      state: active.state == fb.SessionStatus.paused
          ? ActiveSessionState.paused
          : ActiveSessionState.running,
      durationSeconds: session.durationSeconds,
      accumulatedSeconds: active.accumulatedSeconds,
    );
  }

  static FocusSession _toFocusSession(fb.StudySession s) => FocusSession(
        id: s.id,
        durationSeconds: s.durationSeconds,
        // Null only while the server timestamp is pending.
        startedAt: s.startedAt ?? DateTime.now().toUtc(),
        completedAt: s.completedAt,
        runningSeconds: s.runningSeconds,
        awardedPoints: s.awardedPoints,
        status: switch (s.status) {
          fb.SessionStatus.completed => SessionStatus.completed,
          fb.SessionStatus.cancelled => SessionStatus.cancelled,
          fb.SessionStatus.running ||
          fb.SessionStatus.paused =>
            SessionStatus.active,
        },
      );
}

class FirebaseLeaderboardRepository implements LeaderboardRepository {
  const FirebaseLeaderboardRepository();

  static fb.LeaderboardRepository get _repo => fb.LeaderboardRepository.instance;

  @override
  Stream<List<LeaderboardEntry>> watchTop() => _repo.watchTop().map(
        (rows) => [
          for (final r in rows)
            LeaderboardEntry(
              uid: r.uid,
              displayName: r.displayName,
              totalPoints: r.totalPoints,
            ),
        ],
      );

  @override
  Future<void> publishMine() => _repo.publishMine();

  @override
  Future<Achievements> fetchAchievements(int points) async {
    final results = await Future.wait([
      _repo.rankFor(points),
      _repo.size(),
      _repo.completedSessions(),
      _repo.goalDays(),
    ]);
    return Achievements(
      rank: results[0],
      people: results[1],
      completedSessions: results[2],
      goalDays: results[3],
    );
  }
}

/// Haseeb's favourites hook, backed by Danial's favourites repository.
class FirebasePlaceFavourites implements PlaceFavourites {
  const FirebasePlaceFavourites();

  @override
  Stream<List<Place>> watchFavourites() => FavouritesRepository.instance
      .watchFavourites()
      .map((list) => list.map(toPlace).toList());

  @override
  Future<void> saveFavourite(Place place) =>
      FavouritesRepository.instance.saveFavourite(
        FavouritePlace(
          placeId: place.id,
          name: place.name,
          address: place.address ?? '',
          category: place.category.name,
          latitude: place.latitude,
          longitude: place.longitude,
        ),
      );

  @override
  Future<void> removeFavourite(String placeId) =>
      FavouritesRepository.instance.removeFavourite(placeId);

  /// Rebuilds a place from what was saved, so details open without a new
  /// places request.
  static Place toPlace(FavouritePlace f) => Place(
        id: f.placeId,
        name: f.name,
        address: f.address.isEmpty ? null : f.address,
        latitude: f.latitude,
        longitude: f.longitude,
        category: PlaceCategory.values.firstWhere(
          (c) => c.name == f.category,
          orElse: () => PlaceCategory.studyCentre,
        ),
      );
}
