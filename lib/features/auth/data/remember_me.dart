// lib/features/auth/data/remember_me.dart
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/cache/disk_cache.dart';

const _rememberMeKey = 'auth_remember_me';

/// The login screen's "Remember me" box. Supabase always persists the
/// session to disk, so "don't remember me" is honoured on the next cold
/// start instead: the stored session is dropped before the app builds.
class RememberMe {
  RememberMe._();

  static Future<bool> load() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_rememberMeKey) ?? true;
  }

  static Future<void> save(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberMeKey, value);
  }

  /// Call once at launch, after Supabase is initialized. Local scope only —
  /// no network round trip gating the first frame.
  static Future<void> applyOnLaunch() async {
    if (await load()) return;
    final auth = Supabase.instance.client.auth;
    if (auth.currentSession == null) return;
    // The diner's saved profile and chats go with the session, same as a
    // normal sign-out (AuthRepository.signOut).
    try {
      await DiskCache.clearUserData();
    } catch (_) {}
    try {
      await auth.signOut(scope: SignOutScope.local);
    } catch (_) {}
  }
}
