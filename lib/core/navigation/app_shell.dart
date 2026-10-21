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
/// Tapping a nav icon switches straight to that tab with a short fade,
/// the way iOS tab bars (Facebook, Instagram, ...) do — never sliding
/// through every tab in between, as a [PageView] did when jumping from
/// Settings back to Home. Every tab stays alive for the lifetime of the
/// shell (see [_TabStack]), so scroll positions and in-progress forms
/// survive switching away and back.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _bookingsTab = 3;

  int _index = 0;

  @override
  void initState() {
    super.initState();
    NotificationService.bookingToOpen.addListener(_openBookingsForReminder);
    // A reminder tap that launched the app may have landed before this
    // shell existed -- handle it once the first frame is up.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _openBookingsForReminder(),
    );
  }

  @override
  void dispose() {
    NotificationService.bookingToOpen.removeListener(_openBookingsForReminder);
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
      body: _TabStack(
        index: _index,
        children: const [
          CategoryHomeScreen(),
          FavoritesScreen(),
          OffersScreen(),
          BookingsOverviewScreen(),
          SettingsScreen(),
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

/// Shows only the tab at [index], keeping every other tab mounted but
/// offstage — like [IndexedStack], so no tab ever loses its state. The
/// newly selected tab settles in instead of hard-cutting: it fades up
/// while rising a few pixels and easing from just under full size —
/// small enough to read as polish, fast enough never to feel like a wait.
/// Skipped when the device asks for reduced motion. Offstage tabs have
/// their tickers paused, so a hidden screen's animations (shimmers,
/// spinners) don't keep running behind the one in view.
class _TabStack extends StatefulWidget {
  final int index;
  final List<Widget> children;

  const _TabStack({required this.index, required this.children});

  @override
  State<_TabStack> createState() => _TabStackState();
}

class _TabStackState extends State<_TabStack>
    with SingleTickerProviderStateMixin {
  static const _riseDistance = 10.0;
  static const _startScale = 0.985;

  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );
  late final Animation<double> _progress = CurvedAnimation(
    parent: _enter,
    curve: Curves.easeOutCubic,
  );

  @override
  void didUpdateWidget(covariant _TabStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _enter.value = 1;
    } else {
      _enter.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          Offstage(
            offstage: i != widget.index,
            child: TickerMode(
              enabled: i == widget.index,
              // Every tab gets the same wrapper, only the animation
              // differs — swapping the widget type in and out would
              // remount the tab and throw its state away.
              child: _TabEntrance(
                progress: i == widget.index
                    ? _progress
                    : kAlwaysCompleteAnimation,
                riseDistance: _riseDistance,
                startScale: _startScale,
                child: widget.children[i],
              ),
            ),
          ),
      ],
    );
  }
}

/// Fade + small rise + slight scale-up, all driven by one 0→1 [progress].
/// The child is passed through untouched so the tab's subtree is never
/// rebuilt by the animation itself, only repainted.
class _TabEntrance extends StatelessWidget {
  final Animation<double> progress;
  final double riseDistance;
  final double startScale;
  final Widget child;

  const _TabEntrance({
    required this.progress,
    required this.riseDistance,
    required this.startScale,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: progress,
      child: AnimatedBuilder(
        animation: progress,
        child: child,
        builder: (context, child) {
          final t = progress.value;
          return Transform.translate(
            offset: Offset(0, riseDistance * (1 - t)),
            child: Transform.scale(
              scale: startScale + (1 - startScale) * t,
              child: child,
            ),
          );
        },
      ),
    );
  }
}
