import 'package:cloud_firestore/cloud_firestore.dart';

/// Review stored at `places/{placeId}/reviews/{uid}`.
class PlaceReview {
  const PlaceReview({
    required this.uid,
    required this.rating,
    required this.text,
    this.updatedAt,
  });

  final String uid;
  final int rating;
  final String text;
  final DateTime? updatedAt;

  factory PlaceReview.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return PlaceReview(
      uid: doc.id,
      rating: (data['rating'] as num?)?.toInt() ?? 0,
      text: (data['text'] as String?) ?? '',
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// Maximum review length accepted by the UI and validated by the rules.
const int kMaxReviewLength = 500;
