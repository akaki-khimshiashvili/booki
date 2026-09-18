// lib/main.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/supabase_config.dart';
import 'core/services/notification_service.dart';
import 'core/providers/locale_provider.dart';
import 'core/providers/onboarding_provider.dart';
import 'l10n/generated/app_localizations.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/auth/presentation/screens/login_screen.dart';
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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  await SupabaseConfig.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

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
      home: const OnboardingGate(),
    );
  }
}

/// Sits in front of [AuthGate]: shows the first-run welcome flow when
/// there's no session yet and it hasn't been seen on this device, then
/// hands off to the normal login/app gating either way. A session found on
/// launch (already logged in, e.g. app relaunch) skips straight past
/// onboarding regardless of the stored flag — onboarding is a pre-login
/// intro, not something a signed-in user should ever see.
class OnboardingGate extends ConsumerStatefulWidget {
  const OnboardingGate({super.key});

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<OnboardingGate> {
  // Only "Get started" (not Skip, not the "log in instead" link) should
  // land the following LoginScreen in sign-up mode — captured here so it
  // can be threaded through once onboarding flips to seen and this widget
  // rebuilds into the login branch below.
  bool _startInSignUp = false;

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final onboardingSeen = ref.watch(onboardingSeenProvider);

    return authState.when(
      data: (state) {
        if (state.session != null) return const AuthGate();
        if (onboardingSeen == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!onboardingSeen) {
          return OnboardingScreen(
            onFinished: ({required bool startInSignUp}) {
              setState(() => _startInSignUp = startInSignUp);
              ref.read(onboardingSeenProvider.notifier).markSeen();
            },
          );
        }
        return LoginScreen(initialSignUp: _startInSignUp);
      },
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => const _SessionExpiredScreen(),
    );
  }
}

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);

    return authState.when(
      data: (state) {
        final session = state.session;
        if (session != null) {
          return const _PostLoginGate();
        }
        return const LoginScreen();
      },
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => const _SessionExpiredScreen(),
    );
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

/// Once there's a session, decide between the first-login cuisine-interest
/// picker and the normal app shell based on the profile's
/// `interests_onboarded` flag. A profile-fetch error falls through to
/// AppShell rather than blocking the whole app on a transient hiccup —
/// worst case the onboarding screen just doesn't show that one time.
class _PostLoginGate extends ConsumerWidget {
  const _PostLoginGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);

    return profileAsync.when(
      data: (profile) => profile.interestsOnboarded
          ? const AppShell()
          : const CuisineInterestScreen(isOnboarding: true),
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => const AppShell(),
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
              return const Center(child: Text('No venues yet'));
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
          error: (err, _) => Center(child: Text('Failed to load venues: $err')),
        ),
      ),
    );
  }
}
