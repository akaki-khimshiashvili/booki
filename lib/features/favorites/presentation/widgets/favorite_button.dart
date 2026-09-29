// lib/features/favorites/presentation/widgets/favorite_button.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../providers/favorites_provider.dart';
import '../../../auth/presentation/widgets/auth_prompt.dart';

/// A save/heart toggle meant to sit on top of a venue photo — same visual
/// language as the back button already used there (a translucent black
/// circle), so it reads as part of the same button group rather than a
/// bolted-on extra. Used on the venue detail header, the AI chat's venue
/// cards, and anywhere else a venue photo needs a quick save action.
class FavoriteButton extends ConsumerWidget {
  final String venueId;
  final double diameter;
  final double iconSize;

  const FavoriteButton({
    super.key,
    required this.venueId,
    this.diameter = 40,
    this.iconSize = 22,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFavorite = ref.watch(
      favoriteIdsProvider.select(
        (s) => s.valueOrNull?.contains(venueId) ?? false,
      ),
    );
    final l10n = AppLocalizations.of(context)!;

    return Tooltip(
      message: isFavorite ? l10n.removeFromFavorites : l10n.addToFavorites,
      child: SizedBox(
        width: diameter,
        height: diameter,
        child: CircleAvatar(
          backgroundColor: Colors.black.withValues(alpha: 0.5),
          child: IconButton(
            padding: EdgeInsets.zero,
            iconSize: iconSize,
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: Icon(
                isFavorite ? Icons.favorite : Icons.favorite_border,
                key: ValueKey(isFavorite),
                color: isFavorite ? Colors.redAccent : Colors.white,
              ),
            ),
            onPressed: () async {
              // Favorites are saved to the account; a guest who signs in
              // from here gets the venue saved right after.
              if (!await requireSignIn(
                context,
                reason: AuthPromptReason.favorite,
              )) {
                return;
              }
              ref.read(favoriteIdsProvider.notifier).toggle(venueId);
            },
          ),
        ),
      ),
    );
  }
}
