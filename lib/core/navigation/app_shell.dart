// lib/core/navigation/app_shell.dart
import 'package:flutter/material.dart';
import '../services/haptics_service.dart';
import '../services/notification_service.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/chat_launcher_button.dart';
import '../../features/ai_chat/presentation/screens/ai_chat_screen.dart';
import '../../features/auth/presentation/widgets/auth_prompt.dart';
import '../../features/venues/presentation/screens/category_home_screen.dart';
import '../../features/favorites/presentation/screens/favorites_screen.dart';
import '../../features/offers/presentation/screens/offers_screen.dart';
import '../../features/booking/presentation/screens/bookings_overview_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../l10n/generated/app_localizations.dart';

/// Hosts the app's five main sections (Home, Favorites, Offers, Bookings,
/// Settings) behind a single persistent bottom navigation bar. BookiAI
/// isn't a tab — both Home's AI prompt tile and the persistent floating
/// launcher push AiChatScreen as a standalone route.
///
/// Tabs are pageable — a horizontal drag anywhere in the body flips
/// between them exactly like tapping the bottom nav does, with the same
/// sliding pill following along underneath either way (apple-design
/// §2/§7: direct manipulation, and spatial consistency between the two
/// ways of switching tabs — a swipe and a tap land on the same place).
/// [PageView] on its own would dispose a tab's whole widget subtree once
/// it scrolls far enough away, silently losing whatever state that screen
/// held (scroll position, an in-progress form) — the exact regression the
/// former [IndexedStack] was chosen to avoid. Each child is wrapped in
/// [_KeepAlivePage] so every tab still stays alive for the lifetime of the
/// shell, the same guarantee as before, just now also reachable by swipe.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _bookingsTab = 3;

  late final PageController _pageController;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    NotificationService.bookingToOpen.addListener(_openBookingsForReminder);
    // A reminder tap that launched the app may have landed before this
    // shell existed -- handle it once the PageView is attached.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _openBookingsForReminder(),
    );
  }

  @override
  void dispose() {
    NotificationService.bookingToOpen.removeListener(_openBookingsForReminder);
    _pageController.dispose();
    super.dispose();
  }

  /// A "Still coming?" reminder was tapped: close whatever's pushed on top
  /// (a venue, the AI chat) and land on the Bookings tab, where that
  /// booking's card is asking for the answer. The Bookings tab itself
  /// highlights the booking and clears [NotificationService.bookingToOpen].
  void _openBookingsForReminder() {
    if (!mounted || NotificationService.bookingToOpen.value == null) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    _goToTab(_bookingsTab);
  }

  void _goToTab(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    // Tapping a nav icon glides there rather than jump-cutting — the same
    // spatial move a swipe makes, just triggered a different way
    // (apple-design §7 — spatial consistency between the two paths).
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _onPageChanged(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    // Same haptic tick tapping a nav icon gives — landing on a new tab by
    // swipe should feel identical, not like a lesser, silent path.
    HapticsService.tap();
  }

  Future<void> _openAiChat() async {
    HapticsService.tap();
    // Booki AI keeps each diner's conversations, so it needs an account.
    if (!await requireSignIn(context, reason: AuthPromptReason.aiChat)) {
      return;
    }
    if (!mounted) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AiChatScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Content scrolls behind the floating nav on purpose — the nav's own
      // track is a genuinely see-through blur, not an opaque bar, and each
      // tab adds AppBottomNav.reservedHeight(context) as bottom padding on
      // its scrollable/pinned content so nothing ends up trapped under it.
      extendBody: true,
      body: PageView(
        controller: _pageController,
        onPageChanged: _onPageChanged,
        children: const [
          _KeepAlivePage(child: CategoryHomeScreen()),
          _KeepAlivePage(child: FavoritesScreen()),
          _KeepAlivePage(child: OffersScreen()),
          _KeepAlivePage(child: BookingsOverviewScreen()),
          _KeepAlivePage(child: SettingsScreen()),
        ],
      ),
      floatingActionButton: ChatLauncherButton(
        onPressed: _openAiChat,
        promptText: AppLocalizations.of(context)!.aiChatLauncherPrompt,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: AppBottomNav(currentIndex: _index, onTap: _goToTab),
    );
  }
}

/// Keeps a [PageView] child's whole subtree alive once scrolled off-screen,
/// instead of letting it dispose and rebuild from scratch on return —
/// [PageView] otherwise only guarantees this for its immediate neighbors.
class _KeepAlivePage extends StatefulWidget {
  final Widget child;

  const _KeepAlivePage({required this.child});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
