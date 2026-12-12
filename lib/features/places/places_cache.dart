import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/models/place.dart';
import 'location_service.dart';
import 'places_service.dart';

/// The last successful search, kept on the device for offline use.
class CachedPlaces {
  const CachedPlaces({
    required this.places,
    required this.radiusMeters,
    required this.savedAt,
  });

  final List<NearbyPlace> places;
  final int radiusMeters;
  final DateTime savedAt;

  /// Distances recomputed from [origin], nearest first. Use this when the
  /// device knows where it is now but can't reach the places service.
  CachedPlaces from(Coordinates origin) => CachedPlaces(
        radiusMeters: radiusMeters,
        savedAt: savedAt,
        places: [
          for (final p in places)
            (
              place: p.place,
              distanceMeters: Geolocator.distanceBetween(
                origin.latitude,
                origin.longitude,
                p.place.latitude!,
                p.place.longitude!,
              ),
            ),
        ]..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters)),
      );
}

/// Stores the last results per category filter in shared preferences.
///
/// OpenStreetMap data may be stored under its licence (ODbL); the screen keeps
/// the OpenStreetMap credit visible.
class PlacesCache {
  const PlacesCache();

  static const _prefix = 'places_cache_v1_';

  static String _key(PlaceCategory? category) =>
      '$_prefix${category?.name ?? 'all'}';

  Future<void> save(PlaceCategory? category, PlacesSearch search) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(category),
      jsonEncode({
        'savedAt': DateTime.now().toUtc().toIso8601String(),
        'radiusMeters': search.radiusMeters,
        'places': [
          for (final p in search.places)
            {
              'id': p.place.id,
              'name': p.place.name,
              'category': p.place.category.name,
              'address': p.place.address,
              'latitude': p.place.latitude,
              'longitude': p.place.longitude,
              'openingHours': p.place.openingHours,
              'distanceMeters': p.distanceMeters,
            },
        ],
      }),
    );
  }

  /// The saved results for [category]; for a single category with nothing
  /// saved, falls back to the saved "All" results filtered to it.
  Future<CachedPlaces?> load(PlaceCategory? category) async {
    final prefs = await SharedPreferences.getInstance();
    final own = _decode(prefs.getString(_key(category)));
    if (own != null || category == null) return own;
    final all = _decode(prefs.getString(_key(null)));
    if (all == null) return null;
    return CachedPlaces(
      radiusMeters: all.radiusMeters,
      savedAt: all.savedAt,
      places: all.places.where((p) => p.place.category == category).toList(),
    );
  }

  static CachedPlaces? _decode(String? raw) {
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final places = <NearbyPlace>[];
      for (final item in data['places'] as List) {
        final m = item as Map<String, dynamic>;
        final category = PlaceCategory.values
            .where((c) => c.name == m['category'])
            .firstOrNull;
        final lat = (m['latitude'] as num?)?.toDouble();
        final lon = (m['longitude'] as num?)?.toDouble();
        if (category == null || lat == null || lon == null) continue;
        places.add((
          place: Place(
            id: m['id'] as String,
            name: m['name'] as String,
            category: category,
            address: m['address'] as String?,
            latitude: lat,
            longitude: lon,
            openingHours: m['openingHours'] as String?,
          ),
          distanceMeters: (m['distanceMeters'] as num).toDouble(),
        ));
      }
      return CachedPlaces(
        places: places,
        radiusMeters: (data['radiusMeters'] as num).toInt(),
        savedAt: DateTime.parse(data['savedAt'] as String).toLocal(),
      );
    } catch (_) {
      return null; // Unreadable or from an older version: ignore it.
    }
  }
}
