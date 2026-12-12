import 'package:flutter/material.dart';

import '../features/focus/focus_screen.dart';
import '../features/progress/dashboard_screen.dart';
import 'theme.dart';

/// The signed-in app: four tabs (plan section 2).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  static const homeTab = 0;
  static const focusTab = 1;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = HomeShell.homeTab;

  void _go(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          DashboardScreen(onStartFocus: () => _go(HomeShell.focusTab)),
          const FocusScreen(),
          // TODO(haseeb): replace with the nearby places screen.
          const _ComingSoon(
            title: 'Places',
            message: 'Libraries, study centres and cafés near you '
                'will be listed here.',
          ),
          // TODO(danial): replace with My Favourites.
          const _ComingSoon(
            title: 'Favourites',
            message: 'Places you save will be listed here.',
          ),
        ],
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

/// Placeholder until a teammate's screen is merged.
class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
