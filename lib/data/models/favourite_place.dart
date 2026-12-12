import 'package:cloud_firestore/cloud_firestore.dart';

/// Saved place stored at `users/{uid}/favourites/{placeId}`.
///
/// Keeps enough metadata to render the favourites list after sign-in without
/// calling the Places API again.
class FavouritePlace {
  const FavouritePlace({
    required this.placeId,
    required this.name,
    required this.address,
    required this.category,
    this.latitude,
    this.longitude,
    this.savedAt,
  });

  final String placeId;
  final String name;
  final String address;
  final String category;
  final double? latitude;
  final double? longitude;
  final DateTime? savedAt;

  factory FavouritePlace.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return FavouritePlace(
      placeId: doc.id,
      name: (data['name'] as String?) ?? '',
      address: (data['address'] as String?) ?? '',
      category: (data['category'] as String?) ?? '',
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      savedAt: (data['savedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'address': address,
        'category': category,
        'latitude': latitude,
        'longitude': longitude,
        'savedAt': FieldValue.serverTimestamp(),
      };
}
