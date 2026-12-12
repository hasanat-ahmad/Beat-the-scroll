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
      bottomNavigationBar: _TabBar(
        key: const ValueKey('tab-bar'),
        selected: _index,
        onSelect: _go,
        labels: const ['Today', 'Focus', 'Places', 'Saved'],
      ),
    );
  }
}

/// Text-only tabs under a thin rule (design C).
class _TabBar extends StatelessWidget {
  const _TabBar({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.labels,
  });

  final int selected;
  final ValueChanged<int> onSelect;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == selected,
                    child: InkWell(
                      onTap: () => onSelect(i),
                      child: Center(
                        child: Text(
                          labels[i],
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight:
                                i == selected ? FontWeight.w600 : FontWeight.w400,
                            color: i == selected
                                ? theme.colorScheme.onSurface
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
