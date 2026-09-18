// lib/features/offers/presentation/widgets/offer_search_bar.dart
import 'package:flutter/material.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// The Offers tab's search field — same [GlassSearchField] primitive every
/// other search box in the app uses, filtering by restaurant name (or the
/// offer's own headline). Unlike the venue list, there's no separate
/// filter-sheet trigger here: the quick-filter row directly below covers
/// every filter this screen offers, so a second, deeper picker would just
/// duplicate it.
class OfferSearchBar extends StatelessWidget {
  final String initialValue;
  final ValueChanged<String> onChanged;

  const OfferSearchBar({
    super.key,
    required this.initialValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: GlassSearchField(
        hintText: l10n.offersSearchHint,
        initialValue: initialValue,
        onChanged: onChanged,
      ),
    );
  }
}
