// lib/core/providers/onboarding_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _onboardingSeenKey = 'onboarding_seen';

/// Whether the pre-login welcome/intro flow has already run on this
/// device. `null` means "not loaded from disk yet" — [OnboardingGate]
/// shows a bare loading state for that instant rather than flashing the
/// intro (or the login screen) and then swapping, mirroring
/// [LocaleController]'s same null-while-loading convention.
class OnboardingController extends StateNotifier<bool?> {
  OnboardingController() : super(null) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(_onboardingSeenKey) ?? false;
  }

  Future<void> markSeen() async {
    state = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingSeenKey, true);
  }
}

final onboardingSeenProvider =
    StateNotifierProvider<OnboardingController, bool?>((ref) {
      return OnboardingController();
    });
