import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/core/models/place.dart';
import 'package:hackathon/features/places/address_lookup.dart';
import 'package:hackathon/features/places/location_service.dart';
import 'package:hackathon/features/places/nearby_places_screen.dart';
import 'package:hackathon/features/places/places_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const origin = (latitude: 34.1979, longitude: 73.2433);

Map<String, Object> entry(
  int id,
  String name,
  String amenity,
  double latitude,
) {
  return {
    'type': 'node',
    'id': id,
    'lat': latitude,
    'lon': origin.longitude,
    'tags': {'name': name, 'amenity': amenity},
  };
}

http.Response placesResponse(List<Object> elements) => http.Response(
  jsonEncode({'elements': elements}),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('queries the selected category and sorts usable coordinates', () async {
    final client = MockClient((request) async {
      final data = request.url.queryParameters['data']!;
      expect(data, contains('(around:3000,34.1979,73.2433)'));
      expect(data, contains('["amenity"="library"]'));
      expect(data, isNot(contains('["amenity"="cafe"]')));
      return placesResponse([
        entry(1, 'Far library', 'library', 34.205),
        'malformed row',
        {...entry(3, 'Unknown library', 'library', 34.21), 'lat': null},
        {
          'type': 'way',
          'id': 1,
          'center': {'lat': 34.199, 'lon': origin.longitude},
          'tags': {
            'name': 'Close library',
            'amenity': 'library',
            'addr:street': 'Campus Road',
          },
        },
        entry(4, 'Out of range', 'library', 35),
      ]);
    });
    addTearDown(client.close);

    final results = await PlacesService(
      client,
    ).nearby(origin, PlaceCategory.library);

    expect(results.map((result) => result.place.id), [
      'osm_way_1',
      'osm_node_1',
    ]);
    expect(results.first.place.address, 'Campus Road');
    expect(results.last.place.address, isNull);
    expect(results.first.distanceMeters, lessThan(results.last.distanceMeters));
  });

  test('invalid response and rate limits surface as places errors', () async {
    for (final response in [
      http.Response('not JSON', 200),
      http.Response('', 429),
    ]) {
      final client = MockClient((_) async => response);
      addTearDown(client.close);
      await expectLater(
        PlacesService(client).nearby(origin, null),
        throwsA(isA<PlacesFailure>()),
      );
    }
  });

  testWidgets(
    'category changes ignore stale results and search updates the list',
    (tester) async {
      final all = Completer<http.Response>();
      final client = MockClient((request) {
        final query = request.url.queryParameters['data']!;
        if (query.contains('["amenity"="library"]')) return all.future;
        return Future.value(
          placesResponse([
            entry(1, 'Campus Cafe', 'cafe', 34.2),
            entry(2, 'Park Cafe', 'cafe', 34.201),
          ]),
        );
      });
      addTearDown(client.close);

      await tester.pumpWidget(
        MaterialApp(
          home: NearbyPlacesScreen(
            addresses: _noAddresses(),
            locate: () async => origin,
            placesService: PlacesService(client),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Cafés'));
      await tester.pumpAndSettle();
      expect(find.text('Campus Cafe'), findsOneWidget);

      all.complete(placesResponse([entry(3, 'Old Library', 'library', 34.2)]));
      await tester.pumpAndSettle();
      expect(find.text('Old Library'), findsNothing);
      expect(find.text('Campus Cafe'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'park');
      await tester.pumpAndSettle();
      expect(find.text('Campus Cafe'), findsNothing);
      await tester.tap(find.text('Park Cafe'));
      await tester.pumpAndSettle();
      expect(find.text('Place details'), findsOneWidget);
      expect(find.text('No address listed'), findsOneWidget);
    },
  );

  testWidgets('blocked location offers settings and retry', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NearbyPlacesScreen(
          addresses: _noAddresses(),
          locate: () async => throw const LocationFailure(
            'Enable location permission.',
            LocationAction.appSettings,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Enable location permission.'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}

/// An address service that finds nothing, without waiting between requests.
AddressLookup _noAddresses() => AddressLookup(
  client: MockClient((_) async => http.Response('', 503)),
  spacing: Duration.zero,
);
