// lib/features/venues/presentation/widgets/review_section.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../data/venue_review_model.dart';
import '../providers/venue_review_provider.dart';
import 'review_composer_sheet.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../auth/presentation/widgets/auth_prompt.dart';
import '../../../../core/widgets/load_error_view.dart';
import '../../../../l10n/generated/app_localizations.dart';

const _collapsedCharLimit = 150;

class ReviewSection extends ConsumerWidget {
  final String venueId;

  const ReviewSection({super.key, required this.venueId});

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    VenueReview review,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.deleteReviewTitle),
        content: Text(AppLocalizations.of(context)!.deleteReviewMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context)!.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(AppLocalizations.of(context)!.delete),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    if (!context.mounted) return;

    final controller = ref.read(reviewSubmissionProvider.notifier);
    final success = await controller.delete(
      reviewId: review.id,
      venueId: venueId,
    );

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? AppLocalizations.of(context)!.reviewDeleted
              : AppLocalizations.of(context)!.reviewDeleteFailed,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(venueReviewsProvider(venueId));
    final myReview = ref.watch(myReviewProvider(venueId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              AppLocalizations.of(context)!.reviewsTitle,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
            PressFeedback(
              child: OutlinedButton.icon(
                onPressed: () async {
                  if (!await requireSignIn(
                        context,
                        reason: AuthPromptReason.review,
                      ) ||
                      !context.mounted) {
                    return;
                  }
                  showReviewComposer(
                    context,
                    venueId: venueId,
                    existingReview: myReview,
                  );
                },
                icon: Icon(myReview != null ? Icons.edit_outlined : Icons.add),
                label: Text(
                  myReview != null
                      ? AppLocalizations.of(context)!.editYourReview
                      : AppLocalizations.of(context)!.writeReview,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        reviewsAsync.when(
          data: (reviews) {
            if (reviews.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(AppLocalizations.of(context)!.noReviewsBeFirst),
                ),
              );
            }
            return Column(
              children: reviews.map((review) {
                final isMine = myReview?.id == review.id;
                return _ReviewCard(
                  review: review,
                  isMine: isMine,
                  onEdit: isMine
                      ? () => showReviewComposer(
                          context,
                          venueId: venueId,
                          existingReview: review,
                        )
                      : null,
                  onDelete: isMine
                      ? () => _confirmDelete(context, ref, review)
                      : null,
                );
              }).toList(),
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => LoadErrorView(
            error: err,
            onRetry: () => ref.invalidate(venueReviewsProvider(venueId)),
          ),
        ),
      ],
    );
  }
}

class _ReviewCard extends StatefulWidget {
  final VenueReview review;
  final bool isMine;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _ReviewCard({
    required this.review,
    required this.isMine,
    this.onEdit,
    this.onDelete,
  });

  @override
  State<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<_ReviewCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final review = widget.review;
    final comment = review.comment ?? '';
    final isLong = comment.length > _collapsedCharLimit;
    final displayText = _expanded || !isLong
        ? comment
        : '${comment.substring(0, _collapsedCharLimit)}...';

    // Every review is its own flat card now — this app's usual no-shadow
    // surface — instead of "mine" alone getting a tinted box and everyone
    // else's review floating with no container at all. Mine keeps a
    // primary-tinted border so it's still clearly distinct at a glance
    // (apple-design §16 — the hierarchy comes from consistent structure,
    // not an inconsistent one).
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: widget.isMine
              ? colorScheme.primary.withValues(alpha: 0.4)
              : colorScheme.outline.withValues(alpha: 0.12),
          width: widget.isMine ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                child: Text(
                  review.reviewerName.isNotEmpty
                      ? review.reviewerName[0].toUpperCase()
                      : '?',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          widget.isMine
                              ? AppLocalizations.of(context)!.chatSpeakerYou
                              : review.reviewerName,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        if (widget.isMine && review.isAnonymous) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.visibility_off_outlined,
                            size: 14,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      DateFormat(
                        'd MMM y',
                        AppLocalizations.of(context)!.localeName,
                      ).format(review.createdAt),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: List.generate(5, (i) {
                  return Icon(
                    i < review.rating ? Icons.star : Icons.star_border,
                    size: 14,
                    color: Colors.amber,
                  );
                }),
              ),
              if (widget.isMine) ...[
                PressFeedback(
                  child: PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, size: 18),
                    onSelected: (value) {
                      if (value == 'edit') widget.onEdit?.call();
                      if (value == 'delete') widget.onDelete?.call();
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(AppLocalizations.of(context)!.editAction),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(AppLocalizations.of(context)!.delete),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: isLong
                  ? () {
                      HapticsService.tap();
                      setState(() => _expanded = !_expanded);
                    }
                  : null,
              child: RichText(
                text: TextSpan(
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  children: [
                    TextSpan(text: displayText),
                    if (isLong)
                      TextSpan(
                        text: _expanded
                            ? '  ${AppLocalizations.of(context)!.showLess}'
                            : '  ${AppLocalizations.of(context)!.readMore}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
