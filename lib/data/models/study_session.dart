import 'package:cloud_firestore/cloud_firestore.dart';

/// Lifecycle states of a focus session. Mirrors the agreed UI states.
enum SessionStatus { running, paused, completed, cancelled }

SessionStatus sessionStatusFrom(String? value) {
  switch (value) {
    case 'paused':
      return SessionStatus.paused;
    case 'completed':
      return SessionStatus.completed;
    case 'cancelled':
      return SessionStatus.cancelled;
    default:
      return SessionStatus.running;
  }
}

/// Document stored at `users/{uid}/sessions/{sessionId}`.
class StudySession {
  const StudySession({
    required this.id,
    required this.durationSeconds,
    required this.runningSeconds,
    required this.status,
    required this.awardedPoints,
    this.startedAt,
    this.completedAt,
  });

  final String id;
  final int durationSeconds;
  final int runningSeconds;
  final SessionStatus status;
  final int awardedPoints;
  final DateTime? startedAt;
  final DateTime? completedAt;

  bool get isFinished =>
      status == SessionStatus.completed || status == SessionStatus.cancelled;

  factory StudySession.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return StudySession(
      id: doc.id,
      durationSeconds: (data['durationSeconds'] as num?)?.toInt() ?? 0,
      runningSeconds: (data['runningSeconds'] as num?)?.toInt() ?? 0,
      status: sessionStatusFrom(data['status'] as String?),
      awardedPoints: (data['awardedPoints'] as num?)?.toInt() ?? 0,
      startedAt: (data['startedAt'] as Timestamp?)?.toDate(),
      completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
    );
  }
}
