import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

/// User profile, daily goal and progress queries.
///
/// Contract for Hasanat:
///   * [watchProfile] streams `users/{uid}` for the dashboard.
///   * [setDailyGoal] persists the editable goal (1..1440 minutes).
///   * [todayMinutes] / [todayCompletedSessions] use completed sessions only.
///   * [lifetimePoints] comes from the profile document.
class UserRepository {
  UserRepository._();
  static final UserRepository instance = UserRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;
  DocumentReference<Map<String, dynamic>> get _profileRef =>
      _db.collection('users').doc(_uid);

  Stream<AppUser?> watchProfile() => _profileRef.snapshots().map(
        (doc) => doc.exists ? AppUser.fromDoc(doc) : null,
      );

  Future<AppUser?> getProfile() async {
    final snap = await _profileRef.get();
    return snap.exists ? AppUser.fromDoc(snap) : null;
  }

  Future<void> setDailyGoal(int minutes) {
    if (minutes < 1 || minutes > 1440) {
      throw ArgumentError.value(minutes, 'minutes', 'Must be 1..1440');
    }
    return _profileRef.update({'dailyGoalMinutes': minutes});
  }

  /// Minutes studied today (local day boundary; demo uses Pakistan time).
  Future<int> todayMinutes() async {
    final start = _startOfLocalDay();
    final snap = await _completedSessionsSince(start);
    var seconds = 0;
    for (final doc in snap.docs) {
      seconds += (doc.data()['runningSeconds'] as num?)?.toInt() ?? 0;
    }
    return seconds ~/ 60;
  }

  Future<int> todayCompletedSessions() async {
    final snap = await _completedSessionsSince(_startOfLocalDay());
    return snap.size;
  }

  Future<QuerySnapshot<Map<String, dynamic>>> _completedSessionsSince(
    DateTime start,
  ) {
    return _db
        .collection('users')
        .doc(_uid)
        .collection('sessions')
        .where('status', isEqualTo: 'completed')
        .where('completedAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .get();
  }

  static DateTime _startOfLocalDay() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }
}
