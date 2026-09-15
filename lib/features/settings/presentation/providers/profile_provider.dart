// lib/features/settings/presentation/providers/profile_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/config/supabase_config.dart';

class UserProfile {
  final String email;
  final String? fullName;
  /// Optional, diner-entered contact number (see Settings) -- shown to
  /// venue staff alongside a booking so they can actually reach the diner
  /// if needed, same as they already can for a manual walk-in booking.
  /// Null for anyone who hasn't set one yet.
  final String? phone;
  final List<String> cuisineInterests;
  final bool interestsOnboarded;

  UserProfile({
    required this.email,
    this.fullName,
    this.phone,
    this.cuisineInterests = const [],
    this.interestsOnboarded = false,
  });
}

final userProfileProvider = FutureProvider.autoDispose<UserProfile>((
  ref,
) async {
  final client = SupabaseConfig.client;
  final user = client.auth.currentUser;

  if (user == null) {
    throw Exception('Not logged in');
  }

  final data = await client
      .from('profiles')
      .select('full_name, phone, cuisine_interests, interests_onboarded')
      .eq('id', user.id)
      .single();

  return UserProfile(
    email: user.email ?? '',
    fullName: data['full_name'] as String?,
    phone: data['phone'] as String?,
    cuisineInterests: (data['cuisine_interests'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList(),
    interestsOnboarded: data['interests_onboarded'] as bool? ?? false,
  );
});

final profileUpdateProvider =
    StateNotifierProvider<ProfileUpdateController, AsyncValue<void>>((ref) {
      return ProfileUpdateController(ref);
    });

class ProfileUpdateController extends StateNotifier<AsyncValue<void>> {
  ProfileUpdateController(this._ref) : super(const AsyncData(null));

  final Ref _ref;

  Future<bool> updateFullName(String fullName) async {
    state = const AsyncLoading();
    try {
      final client = SupabaseConfig.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) throw Exception('Not logged in');

      await client
          .from('profiles')
          .update({
            'full_name': fullName.trim().isEmpty ? null : fullName.trim(),
          })
          .eq('id', userId);

      state = const AsyncData(null);
      _ref.invalidate(userProfileProvider);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }

  Future<bool> updatePhone(String phone) async {
    state = const AsyncLoading();
    try {
      final client = SupabaseConfig.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) throw Exception('Not logged in');

      await client
          .from('profiles')
          .update({'phone': phone.trim().isEmpty ? null : phone.trim()})
          .eq('id', userId);

      state = const AsyncData(null);
      _ref.invalidate(userProfileProvider);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }

  /// Saves the diner's cuisine interests. [markOnboarded] is true for the
  /// first-login picker (whether they picked anything or hit Skip) and
  /// false when just editing an already-onboarded profile later from
  /// Settings/Home, so re-editing never resets that flag.
  Future<bool> updateCuisineInterests(
    List<String> cuisines, {
    bool markOnboarded = true,
  }) async {
    state = const AsyncLoading();
    try {
      final client = SupabaseConfig.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) throw Exception('Not logged in');

      final update = <String, dynamic>{'cuisine_interests': cuisines};
      if (markOnboarded) update['interests_onboarded'] = true;

      await client.from('profiles').update(update).eq('id', userId);

      state = const AsyncData(null);
      _ref.invalidate(userProfileProvider);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}
