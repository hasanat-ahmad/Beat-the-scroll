import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../core/models/place.dart';
import 'location_service.dart';
import 'place_details_screen.dart';
import 'places_service.dart';

class NearbyPlacesScreen extends StatefulWidget {
  const NearbyPlacesScreen({
    super.key,
    this.favourites,
    this.reviewBuilder,
    this.locate = currentCoordinates,
    this.placesService,
  });

  final PlaceFavourites? favourites;
  final Widget Function(String placeId)? reviewBuilder;
  final Future<Coordinates> Function() locate;
  final PlacesService? placesService;

  @override
  State<NearbyPlacesScreen> createState() => _NearbyPlacesScreenState();
}

class _NearbyPlacesScreenState extends State<NearbyPlacesScreen> {
  http.Client? _client;
  late final _service =
      widget.placesService ?? PlacesService(_client = http.Client());
  Coordinates? _position;
  Future<Coordinates>? _locating;
  PlaceCategory? _category;
  List<NearbyPlace> _places = [];
  String _search = '';
  String? _error;
  LocationAction? _locationAction;
  bool _loading = true;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _client?.close();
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

    try {
      final position = _position ?? await _resolvePosition();
      if (!mounted || request != _request) return;
      _position = position;

      final places = await _service.nearby(position, category);
      if (!mounted || request != _request) return;
      setState(() {
        _places = places;
        _loading = false;
      });
    } on LocationFailure catch (error) {
      _showError(request, error.message, error.action);
    } on PlacesFailure catch (error) {
      _showError(request, error.message);
    } catch (_) {
      _showError(request, 'Could not load nearby places. Try again.');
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

    return RefreshIndicator(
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
                    ? 'No places found within 3 km for this category.'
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
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
