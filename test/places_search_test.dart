import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/core/models/place.dart';
import 'package:hackathon/features/places/places_cache.dart';
import 'package:hackathon/features/places/places_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const origin = (latitude: 34.1979, longitude: 73.2433);

Map<String, Object?> cafe(int id, double latitude) => {
      'type': 'node',
      'id': id,
      'lat': latitude,
      'lon': origin.longitude,
      'tags': {'name': 'Cafe $id', 'amenity': 'cafe'},
    };

http.Response body(List<Object> elements) =>
    http.Response(jsonEncode({'elements': elements}), 200);

void main() {
  test('widens the search until it finds enough places', () async {
    final radii = <String>[];
    final client = MockClient((request) async {
      final query = request.url.queryParameters['data']!;
      radii.add(RegExp(r'around:(\d+)').firstMatch(query)!.group(1)!);
      // Two places close by; ten more only within 10 km.
      if (query.contains('around:3000')) {
        return body([cafe(1, 34.198), cafe(2, 34.199)]);
      }
      return body([
        for (var i = 1; i <= 12; i++) cafe(i, 34.198 + i * 0.004),
      ]);
    });
    addTearDown(client.close);

    final search = await PlacesService(client).search(origin, null);
    expect(radii, ['3000', '10000']);
    expect(search.radiusMeters, 10000);
    expect(search.places.length, 12);
  });

  test('stops at the widest radius when places stay scarce', () async {
    final client = MockClient((_) async => body([cafe(1, 34.198)]));
    addTearDown(client.close);

    final search = await PlacesService(client).search(origin, null);
    expect(search.radiusMeters, PlacesService.searchRadii.last);
    expect(search.places.length, 1);
  });

  test('saved results come back for offline use', () async {
    SharedPreferences.setMockInitialValues({});
    const cache = PlacesCache();
    final client = MockClient((_) async => body([cafe(1, 34.198)]));
    addTearDown(client.close);
    final search = await PlacesService(client).search(origin, null);

    await cache.save(null, search);

    final all = await cache.load(null);
    expect(all!.places.single.place.name, 'Cafe 1');
    expect(all.radiusMeters, search.radiusMeters);

    // A category with nothing saved falls back to the saved "All" results.
    final cafes = await cache.load(PlaceCategory.cafe);
    expect(cafes!.places.single.place.id, 'osm_node_1');
    final libraries = await cache.load(PlaceCategory.library);
    expect(libraries!.places, isEmpty);
  });
}
