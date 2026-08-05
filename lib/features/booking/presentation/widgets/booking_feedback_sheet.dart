// lib/features/booking/presentation/widgets/booking_feedback_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/booking_provider.dart';
import '../../data/booking_repository.dart';
import '../../../venues/presentation/widgets/star_rating_input.dart';
import 'ai_suggestion_rating_input.dart';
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

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    if (_venueRating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.feedbackRatingRequiredMessage)),
      );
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
    _resolved = true;
    ref.read(bookingRepositoryProvider).skipBookingFeedback(widget.bookingId);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final submissionState = ref.watch(bookingFeedbackControllerProvider);
    final isSubmitting = submissionState.isLoading;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.feedbackSheetTitle(widget.venueTitle),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 20),
          Text(
            l10n.feedbackVenueRatingLabel,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          Center(
            child: StarRatingInput(
              rating: _venueRating,
              onChanged: (value) => setState(() => _venueRating = value),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.feedbackAiRatingLabel,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.feedbackAiRatingHint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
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
            decoration: InputDecoration(
              hintText: l10n.feedbackNotesHint,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: isSubmitting ? null : _skip,
                  child: Text(l10n.feedbackSkipButton),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: isSubmitting ? null : _submit,
                  child: isSubmitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.feedbackSubmitButton),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
