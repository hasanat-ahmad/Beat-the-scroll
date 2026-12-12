import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/place.dart';
import 'address_lookup.dart';

abstract interface class PlaceFavourites {
  Stream<List<Place>> watchFavourites();
  Future<void> saveFavourite(Place place);
  Future<void> removeFavourite(String placeId);
}

class PlaceDetailsScreen extends StatefulWidget {
  const PlaceDetailsScreen({
    super.key,
    required this.place,
    this.distanceMeters,
    this.favourites,
    this.reviewBuilder,
    this.addresses,
  });

  /// Looks up an address when the place lists none. Defaults to Nominatim.
  final AddressLookup? addresses;

  final Place place;
  final double? distanceMeters;
  final PlaceFavourites? favourites;
  final Widget Function(String placeId)? reviewBuilder;

  @override
  State<PlaceDetailsScreen> createState() => _PlaceDetailsScreenState();
}

class _PlaceDetailsScreenState extends State<PlaceDetailsScreen> {
  late Stream<List<Place>>? _favourites = widget.favourites?.watchFavourites();
  bool _saving = false;
  late Place _place = widget.place;
  bool _findingAddress = false;

  @override
  void initState() {
    super.initState();
    _findAddress();
  }

  Future<void> _findAddress() async {
    final place = widget.place;
    if (place.address != null ||
        place.latitude == null ||
        place.longitude == null) {
      return;
    }
    setState(() => _findingAddress = true);
    String? address;
    final own = widget.addresses == null ? AddressLookup() : null;
    try {
      address = await (widget.addresses ?? own!)
          .lookup(place.id, place.latitude!, place.longitude!);
    } catch (_) {
      // Offline or unavailable: show that no address is listed.
    } finally {
      own?.close();
    }
    if (!mounted) return;
    setState(() {
      _findingAddress = false;
      if (address != null) _place = place.withAddress(address);
    });
  }

  @override
  void didUpdateWidget(covariant PlaceDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.favourites != widget.favourites) {
      _favourites = widget.favourites?.watchFavourites();
    }
  }

  Future<void> _toggleFavourite(bool saved) async {
    final favourites = widget.favourites;
    if (favourites == null || _saving) return;

    setState(() => _saving = true);
    try {
      if (saved) {
        await favourites.removeFavourite(widget.place.id);
      } else {
        await favourites.saveFavourite(_place);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update favourites. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final place = _place;
    final distance = widget.distanceMeters;
    return Scaffold(
      appBar: AppBar(title: const Text('Place details')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(place.name, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(place.category.label),
          if (distance != null) Text('${formatDistance(distance)} away'),
          const SizedBox(height: 20),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.place_outlined),
            title: Text(
              place.address ??
                  (_findingAddress
                      ? 'Finding the nearest address…'
                      : 'No address listed'),
            ),
          ),
          if (place.openingHours case final hours?)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: const Text('Listed opening hours'),
              subtitle: Text(hours),
            ),
          if (_favourites != null)
            StreamBuilder<List<Place>>(
              stream: _favourites,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Favourites are temporarily unavailable.');
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                final saved = snapshot.data!.any((item) => item.id == place.id);
                return OutlinedButton.icon(
                  onPressed: _saving ? null : () => _toggleFavourite(saved),
                  icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
                  label: Text(
                    _saving
                        ? 'Updating…'
                        : saved
                        ? 'Remove from favourites'
                        : 'Save to favourites',
                  ),
                );
              },
            ),
          if (widget.reviewBuilder case final buildReviews?) ...[
            const SizedBox(height: 24),
            buildReviews(place.id),
          ],
          const SizedBox(height: 16),
          if (place.id.startsWith('osm_')) const OpenStreetMapCredit(),
        ],
      ),
    );
  }
}

String formatDistance(double meters) => meters < 1000
    ? '${meters.floor()} m'
    : '${(meters / 1000).toStringAsFixed(1)} km';

class OpenStreetMapCredit extends StatelessWidget {
  const OpenStreetMapCredit({super.key});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () async {
        try {
          if (await launchUrl(
            Uri.https('www.openstreetmap.org', '/copyright'),
          )) {
            return;
          }
        } on PlatformException {
          // Some devices have no available browser.
        }
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('See openstreetmap.org/copyright')),
          );
        }
      },
      child: const Text('© OpenStreetMap contributors'),
    );
  }
}
