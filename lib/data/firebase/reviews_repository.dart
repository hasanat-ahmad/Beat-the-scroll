import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/place_review.dart';

/// Reviews for a place; one review per user per place (upsert).
///
/// Contract for Haseeb:
///   * `ReviewSection(placeId: ...)` in features/reviews renders everything.
///   * [watchReviews] streams all reviews for a place.
///   * [submitReview] upserts the current user's review and returns.
class ReviewsRepository {
  ReviewsRepository._();
  static final ReviewsRepository instance = ReviewsRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Map<String, dynamic>> _reviews(String placeId) =>
      _db.collection('places').doc(placeId).collection('reviews');

  Stream<List<PlaceReview>> watchReviews(String placeId) => _reviews(placeId)
      .orderBy('updatedAt', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map(PlaceReview.fromDoc).toList());

  Stream<PlaceReview?> watchMyReview(String placeId) =>
      _reviews(placeId).doc(_uid).snapshots().map(
            (doc) =>
                doc.exists ? PlaceReview.fromDoc(doc) : null,
          );

  Future<void> submitReview({
    required String placeId,
    required int rating,
    required String text,
  }) async {
    final trimmed = text.trim();
    if (rating < 1 || rating > 5) {
      throw ArgumentError.value(rating, 'rating', 'Must be 1..5');
    }
    if (trimmed.isEmpty || trimmed.length > kMaxReviewLength) {
      throw ArgumentError.value(
        text,
        'text',
        'Review must be 1..$kMaxReviewLength characters',
      );
    }
    // Saved on the phone at once and uploaded when online; waiting for the
    // server would leave the form spinning offline.
    _reviews(placeId).doc(_uid).set({
      'uid': _uid,
      'rating': rating,
      'text': trimmed,
      'updatedAt': FieldValue.serverTimestamp(),
    }).catchError((Object _) {});
  }
}
