import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/study_session.dart';
import 'session_time.dart';

/// Raised when a session operation is not allowed in the current state.
class SessionException implements Exception {
  SessionException(this.message);
  final String message;

  @override
  String toString() => message;
}


/// Focus session lifecycle with exactly-once reward crediting.
///
/// Contract for Hasanat:
///   * [startSession] / [pauseSession] / [resumeSession] /
///     [completeSession] / [cancelSession] all return the updated session or
///     throw [SessionException] with a readable message.
///   * [watchSessions] streams the user's session history.
///   * [reconcileOnStartup] must run once after sign-in: it cancels an
///     uncertain running interval instead of awarding points.
///
/// Without Cloud Functions, validation happens in client transactions plus
/// Firestore security rules. This is the agreed best available safeguard; it
/// does not fully prove continuous foreground use (see team plan §5).
class SessionRepository {
  SessionRepository._();
  static final SessionRepository instance = SessionRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// One point per completed planned study minute (team decision).
  static const int minimumDurationSeconds = 60;
  static const int maximumDurationSeconds = 120 * 60;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Map<String, dynamic>> get _sessions =>
      _db.collection('users').doc(_uid).collection('sessions');
  DocumentReference<Map<String, dynamic>> get _activeRef =>
      _db.collection('users').doc(_uid).collection('private').doc('activeSession');
  DocumentReference<Map<String, dynamic>> get _profileRef =>
      _db.collection('users').doc(_uid);
  DocumentReference<Map<String, dynamic>> get _leaderboardRef =>
      _db.collection('leaderboard').doc(_uid);

  Stream<List<StudySession>> watchSessions({int limit = 50}) => _sessions
      .orderBy('startedAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((snap) => snap.docs.map(StudySession.fromDoc).toList());

  /// Active session if one exists, used by the timer screen on restart.
  Future<ActiveSession?> getActiveSession() async {
    final snap = await _activeRef.get();
    return snap.exists ? ActiveSession.fromDoc(snap) : null;
  }

  /// Starts a session; fails if one is already active for this user.
  Future<StudySession> startSession(int durationSeconds) async =>
      _readSession(await beginSession(durationSeconds));

  /// [startSession] without reading the session back: one round trip less,
  /// for the timer screen, which only needs the ID.
  Future<String> beginSession(int durationSeconds) async {
    if (durationSeconds < minimumDurationSeconds ||
        durationSeconds > maximumDurationSeconds) {
      throw SessionException('Choose a duration between 1 and 120 minutes.');
    }

    final sessionRef = _sessions.doc();
    await _db.runTransaction((tx) async {
      final active = await tx.get(_activeRef);
      if (active.exists) {
        final state = (active.data()?['state'] as String?) ?? 'running';
        if (state == 'running' || state == 'paused') {
          throw SessionException(
            'You already have a session in progress. Finish or cancel it first.',
          );
        }
      }

      tx.set(sessionRef, {
        'durationSeconds': durationSeconds,
        'runningSeconds': 0,
        'status': 'running',
        'awardedPoints': 0,
        'startedAt': FieldValue.serverTimestamp(),
        'completedAt': null,
      });
      tx.set(_activeRef, {
        'sessionId': sessionRef.id,
        'state': 'running',
        'lastResumedAt': FieldValue.serverTimestamp(),
        'accumulatedSeconds': 0,
      });
    });

    return sessionRef.id;
  }

  /// Pauses a running session, accumulating the running interval.
  Future<StudySession> pauseSession(String sessionId) async {
    await markPaused(sessionId);
    return _readSession(sessionId);
  }

  /// [pauseSession] without reading the session back.
  Future<void> markPaused(String sessionId) async {
    await _runActiveUpdate(sessionId, allowState: 'running', apply: (tx, session, active) {
      final last = (active.data()?['lastResumedAt'] as Timestamp?)?.toDate();
      final accumulated =
          ((active.data()?['accumulatedSeconds'] as num?)?.toInt() ?? 0);
      // Server timestamp of the last resume anchors the interval; the local
      // clock only advances it. Rules require server timestamps on writes.
      final elapsed =
          clampedElapsedSeconds(lastResumedAt: last, now: DateTime.now());
      final running = (session.data()?['runningSeconds'] as num?)?.toInt() ?? 0;
      final newRunning = running + elapsed;

      tx.update(session.reference, {'runningSeconds': newRunning});
      tx.update(_activeRef, {
        'state': 'paused',
        'accumulatedSeconds': accumulated + elapsed,
        'lastResumedAt': null,
      });
    });
  }

  /// Resumes a paused session.
  Future<StudySession> resumeSession(String sessionId) async {
    await markResumed(sessionId);
    return _readSession(sessionId);
  }

  /// [resumeSession] without reading the session back.
  Future<void> markResumed(String sessionId) async {
    await _runActiveUpdate(sessionId, allowState: 'paused', apply: (tx, session, active) {
      tx.update(_activeRef, {
        'state': 'running',
        'lastResumedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Completes a session and credits points exactly once.
  ///
  /// The transaction re-reads the session status, so double taps or replayed
  /// requests can never award the same session twice.
  Future<StudySession> completeSession(String sessionId) async {
    await completeForPoints(sessionId);
    return _readSession(sessionId);
  }

  /// Completes a session and returns the points it earned, without reading
  /// it back. In the same transaction it updates the user's public
  /// leaderboard entry. A repeated call returns the stored award.
  Future<int> completeForPoints(String sessionId) async {
    // Fast idempotent path: a retried completion (e.g. lost reply) returns the
    // stored award instead of failing.
    final pre = await _sessions.doc(sessionId).get();
    if (!pre.exists) throw SessionException('Session not found.');
    final preSession = StudySession.fromDoc(pre);
    if (preSession.status == SessionStatus.completed) {
      return preSession.awardedPoints;
    }
    if (preSession.status == SessionStatus.cancelled) {
      throw SessionException('This session was cancelled.');
    }

    var awarded = 0;
    await _db.runTransaction((tx) async {
      final sessionRef = _sessions.doc(sessionId);
      final session = await tx.get(sessionRef);
      if (!session.exists) throw SessionException('Session not found.');

      final data = session.data()!;
      final status = data['status'] as String?;
      // Idempotent inside the transaction too (race with a concurrent call).
      if (status == 'completed') {
        awarded = (data['awardedPoints'] as num?)?.toInt() ?? 0;
        return;
      }
      if (status == 'cancelled') {
        throw SessionException('This session was cancelled.');
      }

      final planned = (data['durationSeconds'] as num?)?.toInt() ?? 0;
      final running = (data['runningSeconds'] as num?)?.toInt() ?? 0;

      // If still running, add the final interval.
      var total = running;
      final active = await tx.get(_activeRef);
      if (status == 'running' &&
          active.exists &&
          active.data()?['sessionId'] == sessionId) {
        final last =
            (active.data()?['lastResumedAt'] as Timestamp?)?.toDate();
        total += clampedElapsedSeconds(lastResumedAt: last, now: DateTime.now());
      }

      // Never cancel on a short count: the phone clock may simply run behind
      // the server clock, and cancelling would discard a real session. Keep it
      // running so the user can retry; only an explicit cancel ends it.
      if (total < planned) {
        throw SessionException(
          'Session has not reached its planned duration yet '
          '(${total}s of ${planned}s). Keep it running and try again.',
        );
      }

      final profile = await tx.get(_profileRef);
      final profileData = profile.data() ?? const <String, dynamic>{};
      final points = (profileData['totalPoints'] as num?)?.toInt() ?? 0;

      final earned = planned ~/ 60;
      final newTotal = points + earned;

      tx.update(sessionRef, {
        'status': 'completed',
        'runningSeconds': total,
        'awardedPoints': earned,
        'completedAt': FieldValue.serverTimestamp(),
      });
      // Rules accept a points increase only alongside the completion of
      // [lastSessionId] in this same write.
      tx.update(_profileRef, {
        'totalPoints': newTotal,
        'lastSessionId': sessionId,
      });
      tx.set(_leaderboardRef, {
        'displayName': profileData['displayName'] ?? 'Student',
        'totalPoints': newTotal,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.delete(_activeRef);
      awarded = earned;
    });
    return awarded;
  }

  /// Cancels a session without awarding points.
  Future<StudySession> cancelSession(String sessionId) async {
    await _db.runTransaction((tx) async {
      final sessionRef = _sessions.doc(sessionId);
      final session = await tx.get(sessionRef);
      if (!session.exists) throw SessionException('Session not found.');
      final status = session.data()?['status'] as String?;
      if (status == 'completed' || status == 'cancelled') {
        throw SessionException('This session is already finished.');
      }
      tx.update(sessionRef, {
        'status': 'cancelled',
        'completedAt': FieldValue.serverTimestamp(),
      });
      tx.delete(_activeRef);
    });
    return _readSession(sessionId);
  }

  /// Startup reconciliation: an interrupted running interval is uncertain, so
  /// it is cancelled without reward (team plan §5, "Restart" row).
  Future<void> reconcileOnStartup() async {
    final active = await getActiveSession();
    if (active == null) return;

    final session = await _sessions.doc(active.sessionId).get();
    if (!session.exists) {
      await _activeRef.delete();
      return;
    }
    final status = session.data()?['status'] as String?;
    if (status == 'completed' || status == 'cancelled') {
      await _activeRef.delete();
      return;
    }
    if (active.state == SessionStatus.running) {
      // Uncertain interval: cancel conservatively, never auto-award.
      await cancelSession(active.sessionId);
    }
  }

  Future<void> _runActiveUpdate(
    String sessionId, {
    required String allowState,
    required void Function(
      Transaction tx,
      DocumentSnapshot<Map<String, dynamic>> session,
      DocumentSnapshot<Map<String, dynamic>> active,
    ) apply,
  }) async {
    await _db.runTransaction((tx) async {
      final sessionRef = _sessions.doc(sessionId);
      final session = await tx.get(sessionRef);
      final active = await tx.get(_activeRef);

      if (!session.exists) throw SessionException('Session not found.');
      if (!active.exists || active.data()?['sessionId'] != sessionId) {
        throw SessionException('No active session to update.');
      }
      final state = active.data()?['state'] as String?;
      if (state != allowState) {
        throw SessionException(
          allowState == 'running'
              ? 'Session is not running.'
              : 'Session is not paused.',
        );
      }
      final status = session.data()?['status'] as String?;
      if (status == 'completed' || status == 'cancelled') {
        throw SessionException('This session is already finished.');
      }
      apply(tx, session, active);
    });
  }

  Future<StudySession> _readSession(String sessionId) async {
    final snap = await _sessions.doc(sessionId).get();
    return StudySession.fromDoc(snap);
  }
}
