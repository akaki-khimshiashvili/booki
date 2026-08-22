// lib/core/navigation/app_shell.dart
import 'package:flutter/material.dart';
import '../widgets/app_bottom_nav.dart';
import '../../features/venues/presentation/screens/category_home_screen.dart';
import '../../features/ai_chat/presentation/screens/ai_chat_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';

/// Hosts the app's three main sections (Home, BookiAi, Settings) behind a
/// single persistent bottom navigation bar, so switching tabs never rebuilds
/// screen state and the nav bar stays put across the app.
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
      body: IndexedStack(
        index: _index,
        children: [
          CategoryHomeScreen(onOpenAiChat: () => _goToTab(1)),
          const AiChatScreen(),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _index,
        onTap: _goToTab,
      ),
    );
  }
}
