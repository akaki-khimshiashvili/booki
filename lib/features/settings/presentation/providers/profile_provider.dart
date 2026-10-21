// lib/features/settings/presentation/providers/profile_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/cache/disk_cache.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/utils/phone_number.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Which of the diner's names others see when they book or review.
enum NameDisplay {
  fullName('full_name'),
  username('username');

  final String dbValue;
  const NameDisplay(this.dbValue);

  static NameDisplay fromDb(String? value) =>
      value == 'username' ? NameDisplay.username : NameDisplay.fullName;
}

/// Same rule as the database's profiles_username_format check.
final RegExp usernamePattern = RegExp(r'^[a-zA-Z0-9_]{3,32}$');

class UserProfile {
  final String email;
  final String? firstName;
  final String? lastName;
  final String? fullName;
  final String? username;
  final NameDisplay nameDisplay;

  /// The name venues and other diners see — "@username" or the full name,
  /// per [nameDisplay]. Derived by the database (profiles.public_name).
  final String? publicName;

  /// Contact number, required at sign-up — shown to venue staff alongside
  /// a booking so they can actually reach the diner if needed.
  final String? phone;
  final List<String> cuisineInterests;
  final bool interestsOnboarded;

  UserProfile({
    required this.email,
    this.firstName,
    this.lastName,
    this.fullName,
    this.username,
    this.nameDisplay = NameDisplay.fullName,
    this.publicName,
    this.phone,
    this.cuisineInterests = const [],
    this.interestsOnboarded = false,
  });

  /// Every diner needs one before using the app signed in — accounts made
  /// with Google (and older ones) start without, and are asked for it by
  /// ensurePhoneOnFile.
  bool get hasPhone => phone != null && phone!.trim().isNotEmpty;
}

String _profileCacheKey(String userId) =>
    '${DiskCache.userPrefix}${userId}_profile';

/// The signed-in diner's profile, saved on the device: the last known
/// copy shows instantly (and offline), then the fresh one replaces it.
/// Every edit goes through [ProfileUpdateController], which drops the
/// saved copy first — so what's shown right after an edit is never stale.
final userProfileProvider = StreamProvider.autoDispose<UserProfile>((ref) {
  // Reloads for whoever is signed in; a guest has no profile.
  ref.watch(currentUserIdProvider);
  final client = SupabaseConfig.client;
  final user = client.auth.currentUser;

  if (user == null) {
    return Stream.error(Exception('Not logged in'));
  }

  return cachedQuery(
    key: _profileCacheKey(user.id),
    fetch: () => client
        .from('profiles')
        .select(
          'first_name, last_name, full_name, username, name_display, '
          'public_name, phone, cuisine_interests, interests_onboarded',
        )
        .eq('id', user.id)
        .single(),
    parse: (raw) => _parseProfile(raw as Map<String, dynamic>, user.email),
  );
});

UserProfile _parseProfile(Map<String, dynamic> data, String? email) {
  return UserProfile(
    email: email ?? '',
    firstName: data['first_name'] as String?,
    lastName: data['last_name'] as String?,
    fullName: data['full_name'] as String?,
    username: data['username'] as String?,
    nameDisplay: NameDisplay.fromDb(data['name_display'] as String?),
    publicName: data['public_name'] as String?,
    phone: data['phone'] as String?,
    cuisineInterests: (data['cuisine_interests'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList(),
    interestsOnboarded: data['interests_onboarded'] as bool? ?? false,
  );
}

final profileUpdateProvider =
    StateNotifierProvider<ProfileUpdateController, AsyncValue<void>>((ref) {
      return ProfileUpdateController(ref);
    });

/// A specific reason a profile update was turned down.
enum ProfileUpdateError { usernameTaken, invalidPhone }

/// Why a profile field didn't save, in the diner's language, or null to
/// fall back to the field's generic "failed to update" message.
String? profileErrorMessage(AppLocalizations l10n, ProfileUpdateError? error) =>
    switch (error) {
      ProfileUpdateError.usernameTaken => l10n.usernameTaken,
      ProfileUpdateError.invalidPhone => l10n.phoneInvalid,
      null => null,
    };

class ProfileUpdateController extends StateNotifier<AsyncValue<void>> {
  ProfileUpdateController(this._ref) : super(const AsyncData(null));

  final Ref _ref;

  /// Why the last update failed, null when there's nothing more specific
  /// than "it didn't save". The settings screen words it for the diner.
  ProfileUpdateError? lastError;

  /// Writes [fields] to the signed-in diner's profile row and refreshes it.
  Future<bool> _update(Map<String, dynamic> fields) async {
    state = const AsyncLoading();
    lastError = null;
    try {
      final client = SupabaseConfig.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) throw Exception('Not logged in');

      await client.from('profiles').update(fields).eq('id', userId);
      await DiskCache.remove(_profileCacheKey(userId));

      state = const AsyncData(null);
      _ref.invalidate(userProfileProvider);
      return true;
    } on PostgrestException catch (e, st) {
      // 23505: the case-insensitive unique index on username.
      if (e.code == '23505') {
        lastError = ProfileUpdateError.usernameTaken;
      }
      state = AsyncError(e, st);
      return false;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }

  static String? _orNull(String value) =>
      value.trim().isEmpty ? null : value.trim();

  /// full_name is rebuilt from these by the database.
  Future<bool> updateFirstName(String value) =>
      _update({'first_name': _orNull(value)});

  Future<bool> updateLastName(String value) =>
      _update({'last_name': _orNull(value)});

  /// Clearing the username also switches the display back to the full
  /// name, so nobody is left "showing" a username they no longer have.
  Future<bool> updateUsername(String value) {
    final username = _orNull(value);
    return _update({
      'username': username,
      if (username == null) 'name_display': NameDisplay.fullName.dbValue,
    });
  }

  Future<bool> updateNameDisplay(NameDisplay display) =>
      _update({'name_display': display.dbValue});

  /// Stored in the same +995… format sign-up uses; anything that can't be
  /// a mobile number is rejected before it's saved.
  Future<bool> updatePhone(String phone) async {
    final normalized = normalizePhoneNumber(phone);
    if (normalized == null) {
      lastError = ProfileUpdateError.invalidPhone;
      return false;
    }
    return _update({'phone': normalized});
  }

  /// The "complete your profile" step after a Google sign-in (or for an
  /// older account without a phone): name and phone saved together.
  Future<bool> completeProfile({
    required String firstName,
    required String lastName,
    required String phone,
  }) async {
    final normalized = normalizePhoneNumber(phone);
    if (normalized == null) {
      lastError = ProfileUpdateError.invalidPhone;
      return false;
    }
    return _update({
      'first_name': _orNull(firstName),
      'last_name': _orNull(lastName),
      'phone': normalized,
    });
  }

  /// Saves the diner's cuisine interests. [markOnboarded] is true for the
  /// first-login picker (whether they picked anything or hit Skip) and
  /// false when just editing an already-onboarded profile later from
  /// Settings/Home, so re-editing never resets that flag.
  Future<bool> updateCuisineInterests(
    List<String> cuisines, {
    bool markOnboarded = true,
  }) {
    return _update({
      'cuisine_interests': cuisines,
      if (markOnboarded) 'interests_onboarded': true,
    });
  }
}
