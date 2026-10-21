// lib/features/venues/presentation/widgets/review_composer_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_review_model.dart';
import '../providers/venue_review_provider.dart';
import 'star_rating_input.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

const _maxCommentLength = 500;

Future<void> showReviewComposer(
  BuildContext context, {
  required String venueId,
  VenueReview? existingReview,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) =>
        ReviewComposerSheet(venueId: venueId, existingReview: existingReview),
  );
}

class ReviewComposerSheet extends ConsumerStatefulWidget {
  final String venueId;
  final VenueReview? existingReview;

  const ReviewComposerSheet({
    super.key,
    required this.venueId,
    this.existingReview,
  });

  @override
  ConsumerState<ReviewComposerSheet> createState() =>
      _ReviewComposerSheetState();
}

class _ReviewComposerSheetState extends ConsumerState<ReviewComposerSheet> {
  late int _rating;
  late final TextEditingController _commentController;
  late bool _isAnonymous;
  // Validated inline, right under the stars, rather than only surfacing on
  // submit as a toast — the diner sees exactly what's wrong exactly where
  // it's wrong, and it clears itself the moment they fix it below.
  String? _ratingError;

  @override
  void initState() {
    super.initState();
    _rating = widget.existingReview?.rating ?? 0;
    _commentController = TextEditingController(
      text: widget.existingReview?.comment ?? '',
    );
    _isAnonymous = widget.existingReview?.isAnonymous ?? false;
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  void _setRating(int value) {
    setState(() {
      _rating = value;
      _ratingError = null;
    });
  }

  Future<void> _submit() async {
    if (_rating == 0) {
      HapticsService.tap();
      setState(
        () => _ratingError = AppLocalizations.of(context)!.reviewRatingRequired,
      );
      return;
    }

    final controller = ref.read(reviewSubmissionProvider.notifier);
    final success = await controller.submit(
      venueId: widget.venueId,
      rating: _rating,
      comment: _commentController.text.trim().isEmpty
          ? null
          : _commentController.text.trim(),
      isAnonymous: _isAnonymous,
    );

    if (!mounted) return;

    if (success) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.existingReview != null
                ? AppLocalizations.of(context)!.reviewUpdated
                : AppLocalizations.of(context)!.reviewThanks,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.reviewSubmitFailed),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final submissionState = ref.watch(reviewSubmissionProvider);
    final isSubmitting = submissionState.isLoading;
    final isEditing = widget.existingReview != null;
    final l10n = AppLocalizations.of(context)!;

    // SafeArea covers the bottom system inset — Android's classic 3-button
    // nav bar in particular, which otherwise sits right on top of the
    // submit button, since a bottom sheet isn't inset from it by default.
    // The keyboard's own inset (viewInsets.bottom) is added on top of that
    // separately, since it's a dynamic amount SafeArea doesn't account
    // for — so the sheet clears a fixed nav bar AND a shown keyboard, not
    // just whichever one SafeArea alone would have handled.
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle — the same direct-manipulation affordance used
            // on the app's other sheets, signaling this can be pulled
            // closed by hand rather than only dismissed via the buttons.
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isEditing ? l10n.editYourReview : l10n.writeReview,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                PressFeedback(
                  scale: 0.9,
                  child: IconButton(
                    onPressed: () {
                      HapticsService.tap();
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.close_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: colorScheme.surfaceContainerHigh,
                      foregroundColor: colorScheme.onSurfaceVariant,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Center(
              child: StarRatingInput(rating: _rating, onChanged: _setRating),
            ),
            if (_ratingError != null) ...[
              const SizedBox(height: 8),
              Center(
                child: Text(
                  _ratingError!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.error,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            TextField(
              controller: _commentController,
              maxLength: _maxCommentLength,
              maxLines: 4,
              minLines: 3,
              style: TextStyle(color: colorScheme.onSurface),
              decoration: InputDecoration(
                hintText: l10n.reviewCommentHint,
                filled: true,
                fillColor: colorScheme.surfaceContainerHigh,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(16),
              ),
            ),
            const SizedBox(height: 4),
            Material(
              color: colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                title: Text(l10n.postAnonymously),
                subtitle: Text(l10n.postAnonymouslyHint),
                value: _isAnonymous,
                onChanged: (value) {
                  HapticsService.tap();
                  setState(() => _isAnonymous = value);
                },
              ),
            ),
            const SizedBox(height: 20),
            PressFeedback(
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: isSubmitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(isEditing ? l10n.updateReview : l10n.submitReview),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
