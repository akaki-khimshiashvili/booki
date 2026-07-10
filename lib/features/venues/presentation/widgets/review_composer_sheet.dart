// lib/features/venues/presentation/widgets/review_composer_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_review_model.dart';
import '../providers/venue_review_provider.dart';
import 'star_rating_input.dart';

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

  Future<void> _submit() async {
    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a star rating')),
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
                ? 'Review updated'
                : 'Thanks for your review!',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Failed to submit review')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final submissionState = ref.watch(reviewSubmissionProvider);
    final isSubmitting = submissionState.isLoading;
    final isEditing = widget.existingReview != null;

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
            isEditing ? 'Edit your review' : 'Write a review',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          Center(
            child: StarRatingInput(
              rating: _rating,
              onChanged: (value) => setState(() => _rating = value),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _commentController,
            maxLength: _maxCommentLength,
            maxLines: 4,
            minLines: 2,
            decoration: const InputDecoration(
              hintText: 'What did you like most?',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Post anonymously'),
            subtitle: const Text('Your name won\'t be shown with this review'),
            value: _isAnonymous,
            onChanged: (value) => setState(() => _isAnonymous = value),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: isSubmitting ? null : _submit,
              child: isSubmitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(isEditing ? 'Update Review' : 'Submit Review'),
            ),
          ),
        ],
      ),
    );
  }
}
