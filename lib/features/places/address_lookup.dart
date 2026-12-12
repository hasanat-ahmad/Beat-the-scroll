import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Finds a street address for coordinates when OpenStreetMap lists none for
/// the place itself, using Nominatim reverse geocoding.
///
/// The result describes where the place is, not an address the place
/// published, so it reads "Near …". Results are kept on the device, and
/// requests are spaced at least [spacing] apart, as Nominatim's usage policy
/// asks (at most one request per second).
class AddressLookup {
  AddressLookup({
    http.Client? client,
    Uri? endpoint,
    this.spacing = defaultSpacing,
  })  : _client = client ?? http.Client(),
        _endpoint = endpoint ??
            Uri.parse('https://nominatim.openstreetmap.org/reverse');

  final http.Client _client;
  final Uri _endpoint;

  static const defaultSpacing = Duration(milliseconds: 1100);

  /// Minimum time between requests.
  final Duration spacing;
  static const _prefix = 'address_v1_';

  /// Shared across screens so the request spacing holds app-wide.
  static DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  static Future<void> _queue = Future.value();

  /// Closes the HTTP client.
  void close() => _client.close();

  /// A saved address, without a network request.
  Future<String?> saved(String placeId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('$_prefix$placeId');
    } catch (_) {
      return null;
    }
  }

  /// `Near road, area, city`, or null if none could be found.
  /// Throws [AddressLookupFailure] when the service can't be reached, so
  /// callers can stop asking while offline.
  Future<String?> lookup(String placeId, double lat, double lon) async {
    final cached = await saved(placeId);
    if (cached != null) return cached;

    final result = Completer<String?>();
    _queue = _queue.then((_) async {
      try {
        result.complete(await _fetch(lat, lon));
      } catch (e) {
        result.completeError(e);
      }
    });
    final address = await result.future;
    if (address != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('$_prefix$placeId', address);
      } catch (_) {
        // Saving is best effort.
      }
    }
    return address;
  }

  Future<String?> _fetch(double lat, double lon) async {
    final wait = spacing - DateTime.now().difference(_last);
    if (wait > Duration.zero) await Future<void>.delayed(wait);
    _last = DateTime.now();

    final http.Response response;
    try {
      response = await _client.get(
        _endpoint.replace(queryParameters: {
          'format': 'jsonv2',
          'lat': '$lat',
          'lon': '$lon',
          'zoom': '17',
          'addressdetails': '1',
          'accept-language': 'en',
        }),
        headers: {
          'Accept': 'application/json',
          'User-Agent':
              'BeatTheScroll/1.0 (+https://github.com/hasanat-ahmad/Hackathon)',
        },
      ).timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const AddressLookupFailure();
    } on http.ClientException {
      throw const AddressLookupFailure();
    }
    if (response.statusCode != 200) throw const AddressLookupFailure();

    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic>) return null;
      return formatAddress(data['address']);
    } on FormatException {
      return null;
    }
  }

  /// Builds `Near road, area, city` from Nominatim's address parts.
  static String? formatAddress(Object? address) {
    if (address is! Map<String, dynamic>) return null;
    String? pick(List<String> keys) {
      for (final k in keys) {
        final v = address[k];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
      return null;
    }

    final road = pick(['road', 'pedestrian', 'footway', 'street']);
    final area = pick([
      'neighbourhood', 'suburb', 'quarter', 'residential', 'hamlet',
    ]);
    final city = pick([
      'city', 'town', 'village', 'municipality', 'county', 'state_district',
    ]);
    final parts = <String>[];
    for (final p in [road, area, city]) {
      if (p != null && !parts.contains(p)) parts.add(p);
    }
    if (parts.isEmpty) return null;
    return 'Near ${parts.join(', ')}';
  }
}

class AddressLookupFailure implements Exception {
  const AddressLookupFailure();
}
