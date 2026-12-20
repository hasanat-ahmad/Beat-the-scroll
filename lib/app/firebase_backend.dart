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

  @override
  bool get usesPassword => AuthRepository.instance.usesPassword;

  @override
  Future<void> deleteAccount({String? password}) =>
      AuthRepository.instance.deleteAccount(password: password);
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

  /// Saved on the phone at once; uploaded when online.
  @override
  Future<void> setDailyGoal(int minutes) async {
    _offline(UserRepository.instance.setDailyGoal(minutes));
  }
}

class FirebaseSessionRepository implements SessionRepository {
  const FirebaseSessionRepository();

  fb.SessionRepository get _repo => fb.SessionRepository.instance;

  @override
  String newSessionId() => _repo.newSessionId();

  @override
  Future<void> saveSession(SessionResult r) => _repo.saveSession(
        fb.SessionResult(
          id: r.id,
          durationSeconds: r.planned.inSeconds,
          runningSeconds: r.running.inSeconds,
          startedAt: r.startedAt,
          completedAt: r.completedAt,
          completed: r.completed,
        ),
      );

  @override
  Stream<List<FocusSession>> watchSessions() =>
      _repo.watchSessions().map((list) => list.map(_toFocusSession).toList());

  @override
  Stream<bool> watchPendingUploads() => _repo.watchPendingUploads();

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
    List<int> results;
    try {
      // Counts run on the server; offline they fail or never answer.
      results = await Future.wait([
        _repo.rankFor(points),
        _repo.size(),
        _repo.completedSessions(),
      ]).timeout(const Duration(seconds: 5));
    } catch (_) {
      // Offline: work it out from what this phone has seen.
      final rows = await _repo.cachedTop();
      results = [
        rows.where((r) => r.totalPoints > points).length + 1,
        rows.length,
        await _repo.cachedCompletedSessions(),
      ];
    }
    return Achievements(
      rank: results[0],
      people: results[1],
      completedSessions: results[2],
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

  /// Saved on the phone at once; uploaded when online.
  @override
  Future<void> saveFavourite(Place place) async => _offline(
      FavouritesRepository.instance.saveFavourite(
        FavouritePlace(
          placeId: place.id,
          name: place.name,
          address: place.address ?? '',
          category: place.category.name,
          latitude: place.latitude,
          longitude: place.longitude,
        ),
      ));

  @override
  Future<void> removeFavourite(String placeId) async =>
      _offline(FavouritesRepository.instance.removeFavourite(placeId));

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

/// Firestore applies a write to the phone's copy at once and returns its
/// future only when the server confirms. Screens shouldn't wait for that
/// offline, so the confirmation is left to complete in the background.
void _offline(Future<void> write) {
  write.catchError((Object _) {});
}
