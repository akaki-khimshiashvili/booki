// lib/core/navigation/app_shell.dart
import 'package:flutter/material.dart';
import '../widgets/app_bottom_nav.dart';
import '../../features/venues/presentation/screens/category_home_screen.dart';
import '../../features/favorites/presentation/screens/favorites_screen.dart';
import '../../features/booking/presentation/screens/bookings_overview_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';

/// Hosts the app's four main sections (Home, Favorites, Bookings, Settings)
/// behind a single persistent bottom navigation bar, so switching tabs
/// never rebuilds screen state and the nav bar stays put across the app.
/// BookiAI isn't a tab — it's reached from Home's AI prompt tile, which
/// pushes AiChatScreen the normal way since there's no AI tab to switch to.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _goToTab(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Content scrolls behind the floating nav on purpose — the nav's own
      // track is a genuinely see-through blur, not an opaque bar, and each
      // tab adds AppBottomNav.reservedHeight(context) as bottom padding on
      // its scrollable/pinned content so nothing ends up trapped under it.
      extendBody: true,
      body: IndexedStack(
        index: _index,
        children: const [
          CategoryHomeScreen(),
          FavoritesScreen(),
          BookingsOverviewScreen(),
          SettingsScreen(),
        ],
      ),
      bottomNavigationBar: AppBottomNav(currentIndex: _index, onTap: _goToTab),
    );
  }
}
