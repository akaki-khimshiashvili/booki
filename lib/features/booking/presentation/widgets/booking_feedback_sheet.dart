// lib/features/booking/presentation/widgets/booking_feedback_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/booking_provider.dart';
import '../../data/booking_repository.dart';
import '../../../venues/presentation/widgets/star_rating_input.dart';
import 'ai_suggestion_rating_input.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

const _maxNotesLength = 500;

/// Shown automatically once a booking's seat is released — see
/// BookingFeedbackListener. A 1-5 venue rating, an optional 1-10 "how good
/// was the AI's suggestion" score, and optional notes, all stored hidden
/// (never shown as a public review) purely to sharpen future AI chat
/// recommendations. Dismissing this sheet any way (Skip, submitting, tap
/// outside, swipe down) resolves the prompt so it's never shown again for
/// this booking — see the _resolved guard in [_BookingFeedbackSheetState].
Future<void> showBookingFeedbackSheet(
  BuildContext context, {
  required String bookingId,
  required String venueTitle,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) =>
        BookingFeedbackSheet(bookingId: bookingId, venueTitle: venueTitle),
  );
}

class BookingFeedbackSheet extends ConsumerStatefulWidget {
  final String bookingId;
  final String venueTitle;

  const BookingFeedbackSheet({
    super.key,
    required this.bookingId,
    required this.venueTitle,
  });

  @override
  ConsumerState<BookingFeedbackSheet> createState() =>
      _BookingFeedbackSheetState();
}

class _BookingFeedbackSheetState extends ConsumerState<BookingFeedbackSheet> {
  int _venueRating = 0;
  int? _aiRating;
  late final TextEditingController _notesController;
  // Validated inline, right under the stars, rather than only surfacing on
  // submit as a toast — the diner sees exactly what's wrong exactly where
  // it's wrong, and it clears itself the moment they pick a star.
  String? _ratingError;

  // Riverpod forbids ref.read(...) inside dispose() (the element is already
  // torn down by then) — so the repository is captured up front, while ref
  // is still valid, purely so dispose() can fall back to a skip call.
  late final BookingRepository _repo;

  /// Set the moment we've committed to submit or skip, so dispose() doesn't
  /// also fire a redundant skip for a plain tap-outside/swipe-down dismiss.
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController();
    _repo = ref.read(bookingRepositoryProvider);
  }

  @override
  void dispose() {
    if (!_resolved) {
      // Dismissed without an explicit choice (tap outside / swipe down) —
      // treat the same as Skip so the prompt doesn't nag again next visit.
      _repo.skipBookingFeedback(widget.bookingId);
    }
    _notesController.dispose();
    super.dispose();
  }

  void _setVenueRating(int value) {
    setState(() {
      _venueRating = value;
      _ratingError = null;
    });
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    if (_venueRating == 0) {
      HapticsService.tap();
      setState(() => _ratingError = l10n.feedbackRatingRequiredMessage);
      return;
    }

    final controller = ref.read(bookingFeedbackControllerProvider.notifier);
    final success = await controller.submit(
      bookingId: widget.bookingId,
      venueRating: _venueRating,
      aiRating: _aiRating,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
    );

    if (!mounted) return;

    if (success) {
      _resolved = true;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.feedbackThankYouMessage)));
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.feedbackSubmitFailedMessage)));
    }
  }

  void _skip() {
    HapticsService.tap();
    _resolved = true;
    ref.read(bookingRepositoryProvider).skipBookingFeedback(widget.bookingId);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final submissionState = ref.watch(bookingFeedbackControllerProvider);
    final isSubmitting = submissionState.isLoading;

    // SafeArea covers the bottom system inset — Android's classic 3-button
    // nav bar in particular, which otherwise sits right on top of Submit,
    // since a bottom sheet isn't inset from it by default. The keyboard's
    // own inset (viewInsets.bottom) is added on top separately, since it's
    // a dynamic amount SafeArea doesn't account for — so the sheet clears
    // a fixed nav bar AND a shown keyboard, not just one or the other.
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
                    l10n.feedbackSheetTitle(widget.venueTitle),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                PressFeedback(
                  scale: 0.9,
                  child: IconButton(
                    onPressed: isSubmitting ? null : _skip,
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
            Text(
              l10n.feedbackVenueRatingLabel,
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Center(
              child: StarRatingInput(
                rating: _venueRating,
                onChanged: _setVenueRating,
              ),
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
            Text(l10n.feedbackAiRatingLabel, style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(
              l10n.feedbackAiRatingHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            AiSuggestionRatingInput(
              value: _aiRating,
              onChanged: (value) => setState(() => _aiRating = value),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _notesController,
              maxLength: _maxNotesLength,
              maxLines: 3,
              minLines: 2,
              style: TextStyle(color: colorScheme.onSurface),
              decoration: InputDecoration(
                hintText: l10n.feedbackNotesHint,
                filled: true,
                fillColor: colorScheme.surfaceContainerHigh,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(16),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: PressFeedback(
                    child: TextButton(
                      onPressed: isSubmitting ? null : _skip,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(l10n.feedbackSkipButton),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: PressFeedback(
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
                          : Text(l10n.feedbackSubmitButton),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
