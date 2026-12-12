import 'package:flutter/material.dart';

import '../data/firebase/favourites_repository.dart';
import '../features/favourites/favourites_screen.dart';
import '../features/focus/focus_screen.dart';
import '../features/places/nearby_places_screen.dart';
import '../features/places/place_details_screen.dart';
import '../features/progress/dashboard_screen.dart';
import '../features/reviews/review_section.dart';
import 'firebase_backend.dart';

/// The signed-in app: four tabs (plan section 2).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  static const homeTab = 0;
  static const focusTab = 1;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _favourites = FirebasePlaceFavourites();

  int _index = HomeShell.homeTab;

  /// Tabs are built the first time they are opened, so Places does not ask
  /// for location until the user goes there.
  final _opened = <int>{HomeShell.homeTab};

  void _go(int index) => setState(() {
        _index = index;
        _opened.add(index);
      });

  static Widget _reviews(String placeId) => ReviewSection(placeId: placeId);

  Future<void> _openFavourite(String placeId) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final saved = await FavouritesRepository.instance.watchFavourites().first;
      final match = saved.where((f) => f.placeId == placeId);
      if (match.isEmpty) return;
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => PlaceDetailsScreen(
            place: FirebasePlaceFavourites.toPlace(match.first),
            favourites: _favourites,
            reviewBuilder: _reviews,
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text("Couldn't open that place. Check your connection "
              'and try again.'),
        ),
      );
    }
  }

  Widget _tab(int index) {
    if (!_opened.contains(index)) return const SizedBox.shrink();
    return switch (index) {
      0 => DashboardScreen(onStartFocus: () => _go(HomeShell.focusTab)),
      1 => const FocusScreen(),
      2 => const NearbyPlacesScreen(
            favourites: _favourites,
            reviewBuilder: _reviews,
          ),
      _ => FavouritesScreen(onOpenPlace: _openFavourite),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [for (var i = 0; i < 4; i++) _tab(i)],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _go,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            selectedIcon: Icon(Icons.timer),
            label: 'Focus',
          ),
          NavigationDestination(
            icon: Icon(Icons.place_outlined),
            selectedIcon: Icon(Icons.place),
            label: 'Places',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border),
            selectedIcon: Icon(Icons.bookmark),
            label: 'Favourites',
          ),
        ],
      ),
    );
  }
}
