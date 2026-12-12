import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../core/models/place.dart';
import 'address_lookup.dart';
import 'location_service.dart';
import 'places_cache.dart';
import 'place_details_screen.dart';
import 'places_service.dart';

class NearbyPlacesScreen extends StatefulWidget {
  const NearbyPlacesScreen({
    super.key,
    this.favourites,
    this.reviewBuilder,
    this.locate = currentCoordinates,
    this.placesService,
    this.cache = const PlacesCache(),
    this.addresses,
  });

  final PlaceFavourites? favourites;
  final Widget Function(String placeId)? reviewBuilder;
  final Future<Coordinates> Function() locate;
  final PlacesService? placesService;

  /// Last results kept on the device, shown when offline.
  final PlacesCache cache;

  /// Fills in addresses OpenStreetMap doesn't list. Defaults to Nominatim.
  final AddressLookup? addresses;

  @override
  State<NearbyPlacesScreen> createState() => _NearbyPlacesScreenState();
}

class _NearbyPlacesScreenState extends State<NearbyPlacesScreen> {
  http.Client? _client;
  late final _service =
      widget.placesService ?? PlacesService(_client = http.Client());
  late final _addresses = widget.addresses ?? AddressLookup();

  /// Addresses looked up per search, at most; the rest stay unlisted.
  static const _maxLookups = 30;
  Coordinates? _position;
  Future<Coordinates>? _locating;
  PlaceCategory? _category;
  List<NearbyPlace> _places = [];
  String _search = '';
  String? _error;
  LocationAction? _locationAction;
  bool _loading = true;
  int _request = 0;
  int _radius = PlacesService.radiusMeters;

  /// Set while showing saved results instead of a live search.
  DateTime? _cachedAt;
  String? _cacheReason;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _client?.close();
    if (widget.addresses == null) _addresses.close();
    super.dispose();
  }

  Future<void> _load({bool refreshLocation = false}) async {
    final request = ++_request;
    final category = _category;
    if (refreshLocation) _position = null;

    setState(() {
      _error = null;
      _locationAction = null;
      _loading = true;
    });

    Coordinates? position;
    try {
      position = _position ?? await _resolvePosition();
      if (!mounted || request != _request) return;
      _position = position;

      final search = await _service.search(position, category);
      if (!mounted || request != _request) return;
      setState(() {
        _places = search.places;
        _radius = search.radiusMeters;
        _cachedAt = null;
        _cacheReason = null;
        _loading = false;
      });
      _saveToCache(category, search);
      _fillAddresses(request);
    } on LocationFailure catch (error) {
      // Permission problems need the user's action, so show them as errors.
      if (error.action == null &&
          await _showCached(request, category, null, error.message)) {
        return;
      }
      _showError(request, error.message, error.action);
    } on PlacesFailure catch (error) {
      if (await _showCached(request, category, position, error.message)) {
        return;
      }
      _showError(request, error.message);
    } catch (_) {
      _showError(request, 'Could not load nearby places. Try again.');
    }
  }

  Future<void> _saveToCache(
    PlaceCategory? category,
    PlacesSearch search,
  ) async {
    try {
      await widget.cache.save(category, search);
    } catch (_) {
      // Saving is best effort; the live results are already on screen.
    }
  }

  /// Shows the last saved results, with distances from [origin] when the
  /// device knows where it is. Returns false if nothing is saved.
  Future<bool> _showCached(
    int request,
    PlaceCategory? category,
    Coordinates? origin,
    String reason,
  ) async {
    CachedPlaces? cached;
    try {
      cached = await widget.cache.load(category);
    } catch (_) {
      return false;
    }
    if (!mounted || request != _request) return true;
    if (cached == null) return false;
    final shown = origin == null ? cached : cached.from(origin);
    setState(() {
      _places = shown.places;
      _radius = shown.radiusMeters;
      _cachedAt = shown.savedAt;
      _cacheReason = reason;
      _error = null;
      _loading = false;
    });
    _fillAddresses(request, offline: true);
    return true;
  }

  /// Fills in missing addresses, nearest place first, while this search is
  /// still the one on screen. Offline, only saved addresses are used.
  Future<void> _fillAddresses(int request, {bool offline = false}) async {
    var lookups = 0;
    for (final result in List.of(_places)) {
      if (!mounted || request != _request) return;
      final place = result.place;
      if (place.address != null ||
          place.latitude == null ||
          place.longitude == null) {
        continue;
      }
      String? address;
      try {
        address = await _addresses.saved(place.id);
        if (address == null && !offline && lookups < _maxLookups) {
          lookups++;
          address = await _addresses.lookup(
            place.id,
            place.latitude!,
            place.longitude!,
          );
        }
      } on AddressLookupFailure {
        // Offline or refused: keep the saved ones, stop asking.
        offline = true;
      } catch (_) {
        continue;
      }
      if (address == null || !mounted || request != _request) continue;
      final found = address;
      setState(() {
        _places = [
          for (final r in _places)
            r.place.id == place.id
                ? (
                    place: r.place.withAddress(found),
                    distanceMeters: r.distanceMeters,
                  )
                : r,
        ];
      });
    }
  }

  Future<Coordinates> _resolvePosition() async {
    final pending = _locating ??= widget.locate();
    try {
      return await pending;
    } finally {
      if (identical(_locating, pending)) _locating = null;
    }
  }

  void _showError(int request, String message, [LocationAction? action]) {
    if (!mounted || request != _request) return;
    setState(() {
      _error = message;
      _locationAction = action;
      _loading = false;
    });
  }

  Future<void> _openSettings(LocationAction action) async {
    var opened = false;
    try {
      opened = switch (action) {
        LocationAction.appSettings => await Geolocator.openAppSettings(),
        LocationAction.deviceSettings =>
          await Geolocator.openLocationSettings(),
      };
    } on Exception {
      // Platforms can decline requests to launch Settings.
    } on UnsupportedError {
      // Some platforms do not expose a settings launcher.
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Open location settings on your device, then retry.'),
        ),
      );
    }
  }

  Widget _categoryChip(PlaceCategory? category) {
    return ChoiceChip(
      label: Text(category?.filterLabel ?? 'All'),
      selected: _category == category,
      onSelected: (selected) {
        if (!selected || _category == category) return;
        setState(() => _category = category);
        _load();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearby places'),
        actions: [
          IconButton(
            tooltip: 'Refresh location and places',
            onPressed: _loading ? null : () => _load(refreshLocation: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                onChanged: (value) =>
                    setState(() => _search = value.trim().toLowerCase()),
                decoration: const InputDecoration(
                  labelText: 'Search name or address',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                children: [
                  _categoryChip(null),
                  for (final category in PlaceCategory.values)
                    _categoryChip(category),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _results()),
            const OpenStreetMapCredit(),
          ],
        ),
      ),
    );
  }

  Widget _results() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(
          semanticsLabel: 'Loading nearby places',
        ),
      );
    }

    final error = _error;
    if (error != null) {
      final action = _locationAction;
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(error, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Center(
            child: Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton(
                  onPressed: () => _load(),
                  child: const Text('Retry'),
                ),
                if (action != null)
                  OutlinedButton(
                    onPressed: () => _openSettings(action),
                    child: const Text('Open settings'),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    final matches = _places.where((result) {
      final place = result.place;
      return place.name.toLowerCase().contains(_search) ||
          (place.address?.toLowerCase().contains(_search) ?? false);
    }).toList();

    final list = RefreshIndicator(
      onRefresh: () => _load(refreshLocation: true),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: matches.isEmpty ? 1 : matches.length,
        itemBuilder: (context, index) {
          if (matches.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _places.isEmpty
                    ? 'No places found within ${_km(_radius)} for this '
                          'category.'
                    : 'No places match your search.',
                textAlign: TextAlign.center,
              ),
            );
          }

          final result = matches[index];
          final place = result.place;
          return ListTile(
            leading: Icon(switch (place.category) {
              PlaceCategory.library => Icons.local_library_outlined,
              PlaceCategory.studyCentre => Icons.school_outlined,
              PlaceCategory.cafe => Icons.local_cafe_outlined,
            }),
            title: Text(place.name),
            subtitle: Text(
              [place.category.label, place.address].nonNulls.join(' · '),
            ),
            trailing: Text(formatDistance(result.distanceMeters)),
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (context) => PlaceDetailsScreen(
                  place: place,
                  distanceMeters: result.distanceMeters,
                  favourites: widget.favourites,
                  reviewBuilder: widget.reviewBuilder,
                  addresses: _addresses,
                ),
              ),
            ),
          );
        },
      ),
    );

    final cachedAt = _cachedAt;
    if (cachedAt == null) return list;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: theme.colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${_cacheReason ?? 'Offline.'} Showing your last search '
                    'from ${_when(cachedAt)}.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: list),
      ],
    );
  }

  static String _km(int meters) => '${meters ~/ 1000} km';

  static String _when(DateTime t) {
    final now = DateTime.now();
    final time =
        '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
    if (t.year == now.year && t.month == now.month && t.day == now.day) {
      return 'today at $time';
    }
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${t.day} ${months[t.month - 1]} at $time';
  }
}
