import 'package:cloud_firestore/cloud_firestore.dart';

/// Profile document stored at `users/{uid}`.
class AppUser {
  const AppUser({
    required this.uid,
    required this.displayName,
    required this.dailyGoalMinutes,
    required this.totalPoints,
    this.createdAt,
  });

  final String uid;
  final String displayName;
  final int dailyGoalMinutes;
  final int totalPoints;
  final DateTime? createdAt;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return AppUser(
      uid: doc.id,
      displayName: (data['displayName'] as String?) ?? '',
      dailyGoalMinutes: (data['dailyGoalMinutes'] as num?)?.toInt() ?? 60,
      totalPoints: (data['totalPoints'] as num?)?.toInt() ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'displayName': displayName,
        'dailyGoalMinutes': dailyGoalMinutes,
        'totalPoints': totalPoints,
        'createdAt': createdAt == null
            ? FieldValue.serverTimestamp()
            : Timestamp.fromDate(createdAt!),
      };
}
