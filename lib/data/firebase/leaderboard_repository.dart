import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// One row of `leaderboard/{uid}`: the public part of a profile.
class LeaderboardRow {
  const LeaderboardRow({
    required this.uid,
    required this.displayName,
    required this.totalPoints,
  });

  final String uid;
  final String displayName;
  final int totalPoints;

  factory LeaderboardRow.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return LeaderboardRow(
      uid: doc.id,
      displayName: (data['displayName'] as String?) ?? 'Student',
      totalPoints: (data['totalPoints'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Public leaderboard. Each user's entry holds only their display name and
/// points; rules require both to equal their own profile, so an entry cannot
/// claim points the profile doesn't have. Session completion keeps it up to
/// date in the same transaction.
class LeaderboardRepository {
  LeaderboardRepository._();
  static final LeaderboardRepository instance = LeaderboardRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Map<String, dynamic>> get _board =>
      _db.collection('leaderboard');
  DocumentReference<Map<String, dynamic>> get _profileRef =>
      _db.collection('users').doc(_uid);

  Stream<List<LeaderboardRow>> watchTop({int limit = 50}) => _board
      .orderBy('totalPoints', descending: true)
      .limit(limit)
      .snapshots()
      .map((snap) => snap.docs.map(LeaderboardRow.fromDoc).toList());

  /// Copies the profile's name and points into the user's entry, for users
  /// who earned points before the leaderboard existed.
  Future<void> publishMine() async {
    final profile = await _profileRef.get();
    final data = profile.data();
    if (data == null) return;
    final points = (data['totalPoints'] as num?)?.toInt() ?? 0;
    final name = (data['displayName'] as String?) ?? 'Student';
    final mine = await _board.doc(_uid).get();
    final current = mine.data();
    if (current != null &&
        current['totalPoints'] == points &&
        current['displayName'] == name) {
      return;
    }
    await _board.doc(_uid).set({
      'displayName': name,
      'totalPoints': points,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// 1-based position of a user with [points]: users with more points, + 1.
  Future<int> rankFor(int points) async {
    final above = await _board
        .where('totalPoints', isGreaterThan: points)
        .count()
        .get();
    return (above.count ?? 0) + 1;
  }

  /// The leaderboard as last seen on this phone, for offline use.
  Future<List<LeaderboardRow>> cachedTop({int limit = 50}) async {
    final snap = await _board
        .orderBy('totalPoints', descending: true)
        .limit(limit)
        .get(const GetOptions(source: Source.cache));
    return snap.docs.map(LeaderboardRow.fromDoc).toList();
  }

  /// Completed sessions saved on this phone, for offline use.
  Future<int> cachedCompletedSessions() async {
    final snap = await _profileRef
        .collection('sessions')
        .where('status', isEqualTo: 'completed')
        .get(const GetOptions(source: Source.cache));
    return snap.size;
  }

  /// Number of people on the leaderboard.
  Future<int> size() async => (await _board.count().get()).count ?? 0;

  /// Completed sessions, ever.
  Future<int> completedSessions() async {
    final snap = await _profileRef
        .collection('sessions')
        .where('status', isEqualTo: 'completed')
        .count()
        .get();
    return snap.count ?? 0;
  }
}
