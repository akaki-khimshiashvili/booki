// lib/features/onboarding/presentation/screens/onboarding_screen.dart
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/motion.dart';
import '../../../../core/widgets/language_switcher.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// The pre-login welcome flow: what Booki is, how to search with Booki
/// AI, the venue catalog + booking, then a sign-up hand-off — five swipeable
/// pages shown once per device before [LoginScreen] ([OnboardingGate] in
/// main.dart gates it on [onboardingSeenProvider]).
///
/// How the diner left onboarding. Signing up is optional — the app can be
/// browsed as a guest — so Skip goes straight in, while the last page's
/// primary CTA and its "already have an account" link open sign-up and
/// log-in respectively.
enum OnboardingExit { skip, signUp, logIn }

/// [onFinished] fires from three places — Skip, the last page's primary
/// CTA, and its "already have an account" link — and says which.
class OnboardingScreen extends StatefulWidget {
  final void Function(OnboardingExit exit) onFinished;

  const OnboardingScreen({super.key, required this.onFinished});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pageCount = 5;

  final _pageController = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    HapticsService.tap();
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 420),
      curve: kEaseOutStrong,
    );
  }

  void _handlePrimary() {
    if (_index == _pageCount - 1) {
      HapticsService.tap();
      widget.onFinished(OnboardingExit.signUp);
      return;
    }
    _goToPage(_index + 1);
  }

  void _handleSkip() {
    HapticsService.tap();
    widget.onFinished(OnboardingExit.skip);
  }

  void _handleLogIn() {
    HapticsService.tap();
    widget.onFinished(OnboardingExit.logIn);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final isLast = _index == _pageCount - 1;

    final pages = <_OnboardingPageData>[
      _OnboardingPageData(
        brandMark: true,
        title: l10n.onboardingWelcomeTitle,
        subtitle: l10n.onboardingWelcomeSubtitle,
      ),
      _OnboardingPageData(
        icon: Icons.restaurant_rounded,
        title: l10n.onboardingAboutTitle,
        subtitle: l10n.onboardingAboutSubtitle,
      ),
      _OnboardingPageData(
        icon: Icons.auto_awesome_rounded,
        title: l10n.onboardingSearchTitle,
        subtitle: l10n.onboardingSearchSubtitle,
      ),
      _OnboardingPageData(
        icon: Icons.event_seat_rounded,
        title: l10n.onboardingCatalogTitle,
        subtitle: l10n.onboardingCatalogSubtitle,
      ),
      _OnboardingPageData(
        icon: Icons.rocket_launch_rounded,
        title: l10n.onboardingGetStartedTitle,
        subtitle: l10n.onboardingGetStartedSubtitle,
      ),
    ];

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              showBack: _index > 0,
              showSkip: !isLast,
              onBack: () => _goToPage(_index - 1),
              onSkip: _handleSkip,
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _pageCount,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, index) {
                  return AnimatedBuilder(
                    animation: _pageController,
                    child: _OnboardingPageContent(data: pages[index]),
                    builder: (context, child) {
                      var page = index.toDouble();
                      if (_pageController.hasClients &&
                          _pageController.page != null) {
                        page = _pageController.page!;
                      }
                      final reduceMotion = MediaQuery.of(
                        context,
                      ).disableAnimations;
                      final delta = reduceMotion
                          ? 0.0
                          : (page - index).clamp(-1.0, 1.0).abs();
                      // Neighbor pages fade and settle slightly smaller as
                      // they slide off — a soft parallax cue tied 1:1 to the
                      // swipe itself (apple-design §1/§8), not a separate
                      // animation layered on top of it.
                      return Opacity(
                        opacity: 1 - delta * 0.6,
                        child: Transform.scale(
                          scale: 1 - delta * 0.12,
                          child: child,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            _BottomBar(
              pageCount: _pageCount,
              currentIndex: _index,
              pageController: _pageController,
              isLast: isLast,
              onPrimary: _handlePrimary,
              onLogIn: _handleLogIn,
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final bool showBack;
  final bool showSkip;
  final VoidCallback onBack;
  final VoidCallback onSkip;

  const _TopBar({
    required this.showBack,
    required this.showSkip,
    required this.onBack,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
      child: Row(
        children: [
          // Both the back button and Skip stay in the tree at all times —
          // toggling opacity/hit-testing instead of swapping widgets in and
          // out keeps the row's width stable, so the language switcher
          // never hops sideways as pages change.
          AnimatedOpacity(
            opacity: showBack ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            child: IgnorePointer(
              ignoring: !showBack,
              child: PressFeedback(
                child: IconButton(
                  onPressed: onBack,
                  icon: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
          const Spacer(),
          const LanguageSwitcher(),
          const SizedBox(width: 4),
          AnimatedOpacity(
            opacity: showSkip ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            child: IgnorePointer(
              ignoring: !showSkip,
              child: PressFeedback(
                child: TextButton(
                  onPressed: onSkip,
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.onSurfaceVariant,
                  ),
                  child: Text(l10n.onboardingSkip),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingPageData {
  final bool brandMark;
  final IconData? icon;
  final String title;
  final String subtitle;

  const _OnboardingPageData({
    this.brandMark = false,
    this.icon,
    required this.title,
    required this.subtitle,
  });
}

/// Fades and settles a page's icon/title/subtitle in once, the first time
/// that page is built — the same staggered-entrance language as
/// [CuisineInterestScreen]'s tile bloom, just three beats instead of a grid.
class _OnboardingPageContent extends StatefulWidget {
  final _OnboardingPageData data;

  const _OnboardingPageContent({required this.data});

  @override
  State<_OnboardingPageContent> createState() => _OnboardingPageContentState();
}

class _OnboardingPageContentState extends State<_OnboardingPageContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final data = widget.data;
    final curved = CurvedAnimation(parent: _entrance, curve: kEaseOutStrong);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FadeSlideIn(
              animation: curved,
              offset: 18,
              child: data.brandMark
                  ? const _BrandMark()
                  : _IconMark(icon: data.icon!),
            ),
            const SizedBox(height: 40),
            _FadeSlideIn(
              animation: curved,
              offset: 14,
              child: Text(
                data.title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 14),
            _FadeSlideIn(
              animation: curved,
              offset: 10,
              child: Text(
                data.subtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FadeSlideIn extends StatelessWidget {
  final Animation<double> animation;
  final double offset;
  final Widget child;

  const _FadeSlideIn({
    required this.animation,
    required this.child,
    this.offset = 12,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) => Opacity(
        opacity: animation.value,
        child: Transform.translate(
          offset: Offset(0, offset * (1 - animation.value)),
          child: child,
        ),
      ),
    );
  }
}

/// The same circular "B" mark used on the login hero — seeing it again on
/// the very first onboarding page and again moments later on login is a
/// deliberate spatial anchor (apple-design §7), not a coincidence.
class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primary.withValues(alpha: 0.12),
            border: Border.all(color: colorScheme.primary, width: 1.4),
          ),
          alignment: Alignment.center,
          child: Text(
            'B',
            style: GoogleFonts.fraunces(
              fontSize: 42,
              fontWeight: FontWeight.w700,
              color: colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'BOOKI',
          style: theme.textTheme.labelMedium?.copyWith(
            color: colorScheme.onSurface.withValues(alpha: 0.75),
            fontWeight: FontWeight.w600,
            letterSpacing: 4,
          ),
        ),
      ],
    );
  }
}

class _IconMark extends StatelessWidget {
  final IconData icon;

  const _IconMark({required this.icon});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorScheme.primary.withValues(alpha: 0.12),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 52, color: colorScheme.primary),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int pageCount;
  final int currentIndex;
  final PageController pageController;
  final bool isLast;
  final VoidCallback onPrimary;
  final VoidCallback onLogIn;

  const _BottomBar({
    required this.pageCount,
    required this.currentIndex,
    required this.pageController,
    required this.isLast,
    required this.onPrimary,
    required this.onLogIn,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: _PageIndicator(
              pageCount: pageCount,
              controller: pageController,
              currentIndex: currentIndex,
            ),
          ),
          const SizedBox(height: 28),
          PressFeedback(
            child: _PrimaryPill(
              label: isLast ? l10n.onboardingGetStarted : l10n.onboardingNext,
              onTap: onPrimary,
            ),
          ),
          // The "already have an account" link only exists on the last
          // page — AnimatedSize grows/shrinks the slot for it instead of
          // the button block just jumping taller (apple-design §1 — no
          // instant state changes).
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: kEaseOutStrong,
            alignment: Alignment.topCenter,
            child: isLast
                ? Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Center(
                      child: PressFeedback(
                        child: TextButton(
                          onPressed: onLogIn,
                          style: TextButton.styleFrom(
                            foregroundColor: colorScheme.primary,
                          ),
                          child: Text(l10n.haveAccount),
                        ),
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// A continuous "worm" indicator — each dot's width/color is driven by its
/// distance from the controller's live (fractional) page value, so it
/// morphs smoothly *during* the swipe itself rather than snapping once a
/// page settles (apple-design §1: feedback continuous through the gesture).
class _PageIndicator extends StatelessWidget {
  final int pageCount;
  final PageController controller;
  final int currentIndex;

  const _PageIndicator({
    required this.pageCount,
    required this.controller,
    required this.currentIndex,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        var page = currentIndex.toDouble();
        if (controller.hasClients && controller.page != null) {
          page = controller.page!;
        }
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(pageCount, (i) {
            final closeness = 1 - (page - i).abs().clamp(0.0, 1.0);
            final width = lerpDouble(8, 24, closeness)!;
            final color = Color.lerp(
              colorScheme.outline.withValues(alpha: 0.35),
              colorScheme.primary,
              closeness,
            )!;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: width,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Flat gradient pill — deliberately matching the login screen's own CTA
/// (not the app-wide glass button) since this screen hands off straight
/// into it; the label crossfades between "Next" and "Get started" instead
/// of popping so the last swipe doesn't relabel the button mid-blink.
class _PrimaryPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PrimaryPill({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [
            colorScheme.primary,
            colorScheme.primary.withValues(alpha: 0.85),
          ],
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Text(
                label,
                key: ValueKey(label),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colorScheme.onPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
