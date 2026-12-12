import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/study_session.dart';

/// A finished focus session, ready to save.
class SessionResult {
  const SessionResult({
    required this.id,
    required this.durationSeconds,
    required this.runningSeconds,
    required this.startedAt,
    required this.completedAt,
    required this.completed,
  });

  final String id;

  /// The planned length.
  final int durationSeconds;

  /// Time actually spent running, measured on the phone's monotonic clock.
  final int runningSeconds;

  /// Wall-clock start and end, in UTC.
  final DateTime startedAt;
  final DateTime completedAt;

  /// False for a cancelled session, which earns nothing.
  final bool completed;

  /// One point per planned minute of a completed session.
  int get points => completed ? durationSeconds ~/ 60 : 0;
}

/// Focus sessions, saved offline first.
///
/// The timer runs on the phone, so a session needs no connection. When it
/// ends, [saveSession] writes it to Firestore's on-device cache at once, and
/// Firestore uploads it when the phone is online. Security rules check every
/// upload: a completed session must have lasted its planned length, must not
/// overlap the previous one (`lastSessionEnd` on the profile), and adds
/// exactly its points. A session ID can be written once, so a retried upload
/// never counts twice.
class SessionRepository {
  SessionRepository._();
  static final SessionRepository instance = SessionRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const int minimumDurationSeconds = 60;
  static const int maximumDurationSeconds = 120 * 60;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;
  DocumentReference<Map<String, dynamic>> get _profileRef =>
      _db.collection('users').doc(_uid);
  CollectionReference<Map<String, dynamic>> get _sessions =>
      _profileRef.collection('sessions');
  DocumentReference<Map<String, dynamic>> get _leaderboardRef =>
      _db.collection('leaderboard').doc(_uid);

  Stream<List<StudySession>> watchSessions({int limit = 50}) => _sessions
      .orderBy('startedAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((snap) => snap.docs.map(StudySession.fromDoc).toList());

  /// True while some saved sessions have not reached the server yet.
  Stream<bool> watchPendingUploads() => _sessions
      .limit(50)
      .snapshots(includeMetadataChanges: true)
      .map((snap) => snap.metadata.hasPendingWrites);

  /// A new, unique session ID. Works offline.
  String newSessionId() => _sessions.doc().id;

  /// Saves [result] on the phone and queues it for upload. Returns at once;
  /// the returned future completes when the server has accepted it, or
  /// fails if the rules refuse it.
  Future<void> saveSession(SessionResult result) {
    if (result.durationSeconds < minimumDurationSeconds ||
        result.durationSeconds > maximumDurationSeconds) {
      throw ArgumentError.value(result.durationSeconds, 'durationSeconds');
    }
    final batch = _db.batch();
    batch.set(_sessions.doc(result.id), {
      'durationSeconds': result.durationSeconds,
      'runningSeconds': result.runningSeconds,
      'status': result.completed ? 'completed' : 'cancelled',
      'awardedPoints': result.points,
      'startedAt': Timestamp.fromDate(result.startedAt),
      'completedAt': Timestamp.fromDate(result.completedAt),
      'recordedAt': FieldValue.serverTimestamp(),
    });
    if (result.completed) {
      // Increments compose: several sessions saved offline each add their
      // own points when they upload.
      batch.update(_profileRef, {
        'totalPoints': FieldValue.increment(result.points),
        'lastSessionId': result.id,
        'lastSessionEnd': Timestamp.fromDate(result.completedAt),
      });
    }
    final uploaded = batch.commit();

    if (result.completed) {
      // Separate write: if the entry is missing or out of step, the rules
      // refuse only this, and publishing the entry later repairs it.
      _leaderboardRef.set({
        'totalPoints': FieldValue.increment(result.points),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).catchError((Object _) {});
    }
    return uploaded;
  }
}
