import 'package:flutter/material.dart';

import '../../data/firebase/favourites_repository.dart';
import '../../data/models/favourite_place.dart';

/// My Favourites screen.
///
/// [onOpenPlace] connects to Haseeb's place details route; pass the stable
/// place ID and let the places feature resolve details.
class FavouritesScreen extends StatelessWidget {
  const FavouritesScreen({super.key, this.onOpenPlace});

  final void Function(String placeId)? onOpenPlace;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Favourites')),
      body: StreamBuilder<List<FavouritePlace>>(
        stream: FavouritesRepository.instance.watchFavourites(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _ErrorState(message: '${snapshot.error}');
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final places = snapshot.data!;
          if (places.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No saved places yet.\nTap the heart on a place to save it.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            itemCount: places.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final place = places[index];
              return ListTile(
                leading: const Icon(Icons.favorite),
                title: Text(place.name),
                subtitle: Text(
                  place.address.isEmpty ? place.category : place.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: onOpenPlace == null
                    ? null
                    : () => onOpenPlace!(place.placeId),
                trailing: IconButton(
                  tooltip: 'Remove',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _remove(context, place),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _remove(BuildContext context, FavouritePlace place) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await FavouritesRepository.instance.removeFavourite(place.placeId);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not remove ${place.name}: $e')),
      );
    }
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40),
            const SizedBox(height: 8),
            Text(
              'Could not load favourites.\n$message',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
