// lib/features/venues/presentation/providers/randomizer_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The only categories the randomizer's venue search draws from — matches
/// the categories actually surfaced on the home page (see `categories` in
/// category_home_screen.dart). Kept as a local constant instead of an
/// import to avoid a widget screen <-> provider dependency.
const randomizableCategoryKeys = ['restaurant', 'cafe'];

/// Whether the diner wants BookiAI to pick a whole venue (and suggest what
/// to eat there), or already knows the venue and just wants a food pick.
enum RandomizerMode { venue, food }

/// How cuisine should be scoped when BookiAI picks the venue.
enum CuisineScope {
  /// Deliberately ignore usual taste — something different. The default.
  other,

  /// Lean on the diner's saved cuisine interests.
  myInterests,

  /// A specific, hand-picked set of cuisines.
  selectCuisines,
}

/// What the diner wants their AI-picked venue scoped to. Both cuisine and
/// district support "none selected" (fully open) and, for district,
/// multiple at once — the diner might be fine with any of a few
/// neighborhoods.
class RandomizerCriteria {
  final CuisineScope cuisineScope;
  final Set<String> selectedCuisines;
  final Set<String> districtIds;

  const RandomizerCriteria({
    this.cuisineScope = CuisineScope.other,
    this.selectedCuisines = const {},
    this.districtIds = const {},
  });

  RandomizerCriteria copyWith({
    CuisineScope? cuisineScope,
    Set<String>? selectedCuisines,
    Set<String>? districtIds,
  }) {
    return RandomizerCriteria(
      cuisineScope: cuisineScope ?? this.cuisineScope,
      selectedCuisines: selectedCuisines ?? this.selectedCuisines,
      districtIds: districtIds ?? this.districtIds,
    );
  }
}

class RandomizerCriteriaController extends StateNotifier<RandomizerCriteria> {
  RandomizerCriteriaController() : super(const RandomizerCriteria());

  void setCuisineScope(CuisineScope scope) {
    state = state.copyWith(cuisineScope: scope);
  }

  void toggleCuisine(String cuisine) {
    final updated = Set<String>.from(state.selectedCuisines);
    updated.contains(cuisine) ? updated.remove(cuisine) : updated.add(cuisine);
    state = state.copyWith(selectedCuisines: updated);
  }

  void toggleDistrict(String districtId) {
    final updated = Set<String>.from(state.districtIds);
    updated.contains(districtId)
        ? updated.remove(districtId)
        : updated.add(districtId);
    state = state.copyWith(districtIds: updated);
  }

  void clearDistricts() => state = state.copyWith(districtIds: {});

  void reset() => state = const RandomizerCriteria();
}

/// Kept alive for the app session (not autoDispose) so re-opening the
/// randomizer remembers the diner's last picks instead of resetting them.
final randomizerCriteriaProvider =
    StateNotifierProvider<RandomizerCriteriaController, RandomizerCriteria>((
      ref,
    ) {
      return RandomizerCriteriaController();
    });
