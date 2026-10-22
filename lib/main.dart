// lib/main.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/supabase_config.dart';
import 'core/services/notification_service.dart';
import 'core/providers/locale_provider.dart';
import 'core/providers/onboarding_provider.dart';
import 'l10n/generated/app_localizations.dart';
import 'features/auth/data/remember_me.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/auth/presentation/screens/complete_profile_screen.dart';
import 'features/auth/presentation/widgets/auth_prompt.dart';
import 'features/auth/presentation/widgets/email_confirmation_listener.dart';
import 'core/widgets/language_switcher.dart';
import 'features/venues/presentation/providers/venue_provider.dart';
import 'features/venues/presentation/widgets/venue_card.dart';
import 'features/venues/presentation/screens/venue_detail_screen.dart';
import 'core/navigation/app_shell.dart';
import 'core/theme/app_theme.dart';
import 'core/providers/theme_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'features/onboarding/presentation/screens/cuisine_interest_screen.dart';
import 'features/onboarding/presentation/screens/onboarding_screen.dart';
import 'features/settings/presentation/providers/profile_provider.dart';
import 'core/widgets/load_error_view.dart';
import 'core/widgets/responsive_scale.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Portrait only: every screen is laid out for a phone held upright.
  // The Android manifest and iOS Info.plist say the same, so the app
  // never starts sideways either.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await dotenv.load(fileName: ".env");
  await SupabaseConfig.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    publishableKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );
  await RememberMe.applyOnLaunch();

  await GoogleFonts.pendingFonts();
  // Fire-and-forget: notification permission prompts shouldn't gate the
  // app's first frame. BookingOutcomeListener (mounted once logged in)
  // only calls NotificationService.show after this has had time to
  // finish in practice.
  unawaited(NotificationService.initialize());
  runApp(const ProviderScope(child: BookiApp()));
}

class BookiApp extends ConsumerWidget {
  const BookiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeControllerProvider);
    final themeMode = ref.watch(themeControllerProvider);

    return MaterialApp(
      title: 'Booki',
      themeMode: themeMode,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      localeResolutionCallback: (deviceLocale, supported) {
        for (final l in supported) {
          if (l.languageCode == deviceLocale?.languageCode) return l;
        }
        return const Locale('en');
      },
      // Wraps every route, dialog and sheet (they all live in the
      // Navigator this builder receives).
      builder: (context, child) => EmailConfirmationListener(
        child: ResponsiveScale(child: child ?? const SizedBox.shrink()),
      ),
      home: const OnboardingGate(),
    );
  }
}

/// The app's root. Booki can be browsed without an account, so there's no
/// login wall: the first launch shows the welcome flow once, and then —
/// signed in or not — the app itself. Anything that needs an account asks
/// for one at the moment it's tapped (see requireSignIn).
///
/// Guests and signed-in diners get the very same [AppShell] in the same
/// spot, so logging in from inside the app keeps the tab, scroll position
/// and whatever was open instead of rebuilding everything. The only
/// detour is a brand-new account's one-time cuisine-interest picker.
class OnboardingGate extends ConsumerStatefulWidget {
  const OnboardingGate({super.key});

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<OnboardingGate> {
  void _finishOnboarding(OnboardingExit exit) {
    ref.read(onboardingSeenProvider.notifier).markSeen();
    if (exit == OnboardingExit.skip) return;
    // "Get started" / "Log in" on the last page: open that right away, on
    // top of the app they'll land in once it closes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      openAuthScreen(context, signUp: exit == OnboardingExit.signUp);
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final onboardingSeen = ref.watch(onboardingSeenProvider);
    final signedIn = ref.watch(isSignedInProvider);

    if (authState.hasError) return const _SessionExpiredScreen();

    if (!signedIn) {
      if (onboardingSeen == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (!onboardingSeen) {
        return OnboardingScreen(onFinished: _finishOnboarding);
      }
      return const AppShell();
    }

    // Signed in without a mobile number (a first Google sign-in, or an
    // older account): ask for it before anything else, over whatever is
    // showing — see ensurePhoneOnFile.
    ref.listen(userProfileProvider, (_, next) {
      final profile = next.valueOrNull;
      if (profile != null && !profile.hasPhone) ensurePhoneOnFile(context);
    });

    // Signed in: a new account picks cuisine interests once. While the
    // profile loads (or if it fails), stay on the app rather than flashing
    // a spinner over it.
    final profile = ref.watch(userProfileProvider).valueOrNull;
    if (profile != null && !profile.interestsOnboarded) {
      return const CuisineInterestScreen(isOnboarding: true);
    }
    return const AppShell();
  }
}

/// Shown when the auth state stream errors out — in practice this is
/// almost always Supabase's background token-refresh failing with a
/// retryable network error (e.g. no connectivity), which otherwise has no
/// recovery path in the UI. Signing out locally clears the broken session
/// so the auth stream settles back into a normal signed-out state.
class _SessionExpiredScreen extends ConsumerWidget {
  const _SessionExpiredScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.sessionExpiredMessage, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () async {
                  try {
                    await ref.read(authRepositoryProvider).signOut();
                  } catch (_) {
                    // Local session is already cleared synchronously by
                    // signOut(); ignore failures reaching the server (e.g.
                    // still offline) to revoke it remotely.
                  }
                },
                child: Text(l10n.logIn),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final venuesAsync = ref.watch(venuesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Booki'),
        actions: [
          const LanguageSwitcher(),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(venuesProvider),
        child: venuesAsync.when(
          data: (venues) {
            if (venues.isEmpty) {
              return Center(
                child: Text(AppLocalizations.of(context)!.noVenuesYet),
              );
            }
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: venues.length,
              itemBuilder: (context, index) {
                final venue = venues[index];
                return VenueCard(
                  venue: venue,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => VenueDetailScreen(venueId: venue.id),
                      ),
                    );
                  },
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => LoadErrorView(
            error: err,
            onRetry: () => ref.invalidate(venuesProvider),
          ),
        ),
      ),
    );
  }
}
