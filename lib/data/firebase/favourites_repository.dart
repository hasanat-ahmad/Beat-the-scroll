import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/favourite_place.dart';

/// Saved places for the current user.
///
/// Contract for Haseeb:
///   * [watchFavourites] streams the signed-in user's favourites.
///   * [saveFavourite] is idempotent: saving the same place twice is a no-op
///     update, never a duplicate.
///   * [removeFavourite] deletes by stable place ID.
///   * [isFavourite] drives the toggle on place details.
class FavouritesRepository {
  FavouritesRepository._();
  static final FavouritesRepository instance = FavouritesRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Map<String, dynamic>> get _favourites =>
      _db.collection('users').doc(_uid).collection('favourites');

  Stream<List<FavouritePlace>> watchFavourites() => _favourites
      .orderBy('savedAt', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map(FavouritePlace.fromDoc).toList());

  Stream<bool> isFavourite(String placeId) =>
      _favourites.doc(placeId).snapshots().map((doc) => doc.exists);

  Future<void> saveFavourite(FavouritePlace place) =>
      _favourites.doc(place.placeId).set(place.toMap());

  Future<void> removeFavourite(String placeId) =>
      _favourites.doc(placeId).delete();

  Future<void> toggleFavourite(FavouritePlace place) async {
    final doc = await _favourites.doc(place.placeId).get();
    if (doc.exists) {
      await doc.reference.delete();
    } else {
      await doc.reference.set(place.toMap());
    }
  }
}
