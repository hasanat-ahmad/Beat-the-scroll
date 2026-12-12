import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../core/models/place.dart';
import 'location_service.dart';

typedef NearbyPlace = ({Place place, double distanceMeters});

/// Places found, and how far the search had to reach to find them.
typedef PlacesSearch = ({List<NearbyPlace> places, int radiusMeters});

class PlacesFailure implements Exception {
  const PlacesFailure(this.message);

  final String message;
}

class PlacesService {
  PlacesService(this._client, {Uri? endpoint})
    : _endpoint =
          endpoint ??
          Uri.parse(
            const String.fromEnvironment(
              'OVERPASS_URL',
              defaultValue: 'https://ovp.dresel.systems/api-as/interpreter',
            ),
          );

  final http.Client _client;
  final Uri _endpoint;
  static const radiusMeters = 3000;

  /// The search widens through these radii until it finds [enoughResults],
  /// so a small town gets city-wide results and a big city stays nearby.
  static const searchRadii = [3000, 10000, 25000];
  static const enoughResults = 10;

  static const _selectors = {
    PlaceCategory.library: ['["amenity"="library"]'],
    PlaceCategory.studyCentre: [
      r'["amenity"~"^(prep_school|training|education_centre)$"]',
      '["education"="prep_school"]',
      '["office"="tutoring"]',
    ],
    PlaceCategory.cafe: ['["amenity"="cafe"]'],
  };

  /// Searches nearby first, then further out while results are scarce.
  Future<PlacesSearch> search(
    Coordinates origin,
    PlaceCategory? category,
  ) async {
    var places = <NearbyPlace>[];
    var radius = searchRadii.first;
    for (radius in searchRadii) {
      places = await nearby(origin, category, radiusMeters: radius);
      if (places.length >= enoughResults) break;
    }
    return (places: places, radiusMeters: radius);
  }

  Future<List<NearbyPlace>> nearby(
    Coordinates origin,
    PlaceCategory? category, {
    int radiusMeters = PlacesService.radiusMeters,
  }) async {
    final categories = category == null ? PlaceCategory.values : [category];
    final around =
        '(around:$radiusMeters,${origin.latitude},${origin.longitude})';
    final statements = [
      for (final category in categories)
        for (final selector in _selectors[category]!) 'nwr$around$selector;',
    ].join();
    final query = '[out:json][timeout:25];($statements);out center;';
    final request = _endpoint.replace(
      queryParameters: {..._endpoint.queryParameters, 'data': query},
    );

    try {
      final response = await _client
          .get(
            request,
            headers: {
              'Accept': 'application/json',
              'User-Agent':
                  'BeatTheScroll/1.0 (+https://github.com/hasanat-ahmad/Hackathon)',
            },
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 429) {
        throw const PlacesFailure(
          'The places service is busy. Try again shortly.',
        );
      }
      if (response.statusCode != 200) {
        throw const PlacesFailure(
          'The places service is temporarily unavailable.',
        );
      }

      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic> || data['elements'] is! List) {
        throw const FormatException('Missing elements');
      }
      if (data['remark'] is String) {
        throw const PlacesFailure(
          'The places service could not finish the search.',
        );
      }

      final results = <String, NearbyPlace>{};
      for (final element in data['elements'] as List) {
        if (element is! Map<String, dynamic>) continue;
        final place = _parsePlace(element);
        if (place == null || (category != null && place.category != category)) {
          continue;
        }

        final distance = Geolocator.distanceBetween(
          origin.latitude,
          origin.longitude,
          place.latitude!,
          place.longitude!,
        );
        // Ways and relations can intersect the search circle with their center outside it.
        if (distance <= radiusMeters) {
          results[place.id] = (place: place, distanceMeters: distance);
        }
      }
      return results.values.toList()..sort((first, second) {
        final comparison = first.distanceMeters.compareTo(
          second.distanceMeters,
        );
        return comparison == 0
            ? first.place.id.compareTo(second.place.id)
            : comparison;
      });
    } on TimeoutException {
      throw const PlacesFailure('The places request timed out. Try again.');
    } on http.ClientException {
      throw const PlacesFailure(
        'Could not reach the places service. Check your connection.',
      );
    } on FormatException {
      throw const PlacesFailure(
        'The places service returned an unreadable response.',
      );
    }
  }

  Place? _parsePlace(Map<String, dynamic> element) {
    final type = element['type'];
    final id = element['id'];
    final tags = element['tags'];
    if (!['node', 'way', 'relation'].contains(type) ||
        id is! int ||
        id <= 0 ||
        tags is! Map<String, dynamic>) {
      return null;
    }

    final center = element['center'];
    final coordinates = center is Map<String, dynamic> ? center : element;
    final latitude = _coordinate(coordinates['lat'], 90);
    final longitude = _coordinate(coordinates['lon'], 180);
    if (latitude == null || longitude == null) return null;

    final category = switch (tags['amenity']) {
      'library' => PlaceCategory.library,
      'cafe' => PlaceCategory.cafe,
      'prep_school' ||
      'training' ||
      'education_centre' => PlaceCategory.studyCentre,
      _
          when tags['education'] == 'prep_school' ||
              tags['office'] == 'tutoring' =>
        PlaceCategory.studyCentre,
      _ => null,
    };
    if (category == null) return null;

    final street = [
      _text(tags['addr:housenumber']),
      _text(tags['addr:street']) ?? _text(tags['addr:place']),
    ].nonNulls.join(' ');
    final address = [
      if (street.isNotEmpty) street,
      _text(tags['addr:city']),
      _text(tags['addr:postcode']),
    ].nonNulls.join(', ');

    return Place(
      id: 'osm_${type}_$id',
      name:
          _text(tags['name']) ??
          _text(tags['name:en']) ??
          'Unnamed ${category.label.toLowerCase()}',
      address: _text(tags['addr:full']) ?? _text(address),
      latitude: latitude,
      longitude: longitude,
      category: category,
      openingHours: _text(tags['opening_hours']),
    );
  }

  double? _coordinate(Object? value, double maximum) {
    if (value is! num || !value.isFinite || value.abs() > maximum) return null;
    return value.toDouble();
  }

  String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;
}
