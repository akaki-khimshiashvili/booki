// lib/features/favorites/presentation/providers/favorites_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/favorite_repository.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

final favoriteRepositoryProvider = Provider<FavoriteRepository>((ref) {
  return FavoriteRepository();
});

/// The current user's saved venue ids, shared across every screen that
/// shows a save/heart toggle (venue detail, AI chat's venue cards, the
/// Favorites tab itself) so toggling from any one of them updates all the
/// others immediately.
final favoriteIdsProvider =
    StateNotifierProvider<FavoriteIdsController, AsyncValue<Set<String>>>((
      ref,
    ) {
      // Rebuilt (and so reloaded) whenever the signed-in user changes.
      ref.watch(currentUserIdProvider);
      return FavoriteIdsController(ref.watch(favoriteRepositoryProvider));
    });

class FavoriteIdsController extends StateNotifier<AsyncValue<Set<String>>> {
  FavoriteIdsController(this._repository) : super(const AsyncLoading()) {
    _loading = _load();
  }

  final FavoriteRepository _repository;
  late Future<void> _loading;

  Future<void> _load() async {
    try {
      final ids = await _repository.fetchFavoriteVenueIds();
      state = AsyncData(ids);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> refresh() => _loading = _load();

  bool isFavorite(String venueId) =>
      state.valueOrNull?.contains(venueId) ?? false;

  /// Flips [venueId]'s saved state optimistically, then persists it —
  /// reverts the local flip if the write fails so the UI never lies about
  /// what's actually saved.
  Future<void> toggle(String venueId) async {
    // Right after signing in (a guest tapped the heart), this user's
    // favorites are still loading — flip against the real list, not an
    // empty placeholder that the load would then overwrite.
    if (state.isLoading) await _loading;
    final current = state.valueOrNull ?? <String>{};
    final wasFavorite = current.contains(venueId);
    final optimistic = Set<String>.of(current);
    wasFavorite ? optimistic.remove(venueId) : optimistic.add(venueId);
    state = AsyncData(optimistic);

    try {
      if (wasFavorite) {
        await _repository.removeFavorite(venueId);
      } else {
        await _repository.addFavorite(venueId);
      }
    } catch (_) {
      // Revert — the write didn't actually happen.
      state = AsyncData(current);
    }
  }
}
