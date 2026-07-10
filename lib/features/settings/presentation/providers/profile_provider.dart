// lib/features/settings/presentation/providers/profile_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/config/supabase_config.dart';

class UserProfile {
  final String email;
  final String? fullName;

  UserProfile({required this.email, this.fullName});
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
      .select('full_name')
      .eq('id', user.id)
      .single();

  return UserProfile(
    email: user.email ?? '',
    fullName: data['full_name'] as String?,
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
}
