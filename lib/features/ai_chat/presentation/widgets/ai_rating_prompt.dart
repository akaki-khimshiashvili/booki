// lib/features/ai_chat/presentation/widgets/ai_rating_prompt.dart
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/apple_spring.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

enum AiRating { bad, fine, great }

extension AiRatingValue on AiRating {
  /// The value stored in ai_chat_ratings.rating.
  String get value => name;
}

/// The "How is Booki AI doing?" Bad / Fine / Great strip that sits on top of
/// the chat composer, and the thank-you that replaces it in the same spot
/// once the diner votes.
///
/// Motion (apple-design): presence runs on one critically damped spring
/// (damping 1.0, response 0.35) that drives height, opacity and a slight
/// scale together, anchored to the composer's top edge — so the strip
/// materializes up out of the composer and collapses back into it along the
/// same path (§7). The spring always starts from its current value, so
/// flipping [visible] mid-flight redirects smoothly instead of jumping (§3).
/// The ask → thanks swap is a cross-fade in place, with the height change
/// between them smoothed rather than popped. Under reduced motion it's a
/// short fade only (§14).
class AiRatingPrompt extends StatefulWidget {
  final bool visible;

  /// True once the diner voted: shows the thank-you instead of the question.
  final bool thanked;
  final ValueChanged<AiRating> onRate;
  final VoidCallback onDismiss;

  const AiRatingPrompt({
    super.key,
    required this.visible,
    required this.thanked,
    required this.onRate,
    required this.onDismiss,
  });

  @override
  State<AiRatingPrompt> createState() => _AiRatingPromptState();
}

class _AiRatingPromptState extends State<AiRatingPrompt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _presence = AnimationController.unbounded(
    vsync: this,
    value: widget.visible ? 1 : 0,
  );

  bool get _reduceMotion =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  @override
  void didUpdateWidget(AiRatingPrompt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) _animateTo(widget.visible ? 1 : 0);
  }

  void _animateTo(double target) {
    if (_reduceMotion) {
      _presence.animateTo(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.linear,
      );
      return;
    }
    // From the live value and velocity, so an interrupted exit reverses
    // without a seam.
    // A spring comes to rest within a tolerance of its target, not exactly
    // on it — snap the last hair so a collapsed strip leaves the tree
    // entirely instead of lingering at a sub-pixel height. (The future only
    // completes if the spring wasn't interrupted by a newer one.)
    _presence
        .animateWith(
          SpringSimulation(
            appleSpring(response: 0.35),
            _presence.value,
            target,
            _presence.velocity,
          ),
        )
        .then((_) {
          if (mounted) _presence.value = target;
        });
  }

  @override
  void dispose() {
    _presence.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _presence,
      builder: (context, child) {
        final t = _presence.value.clamp(0.0, 1.0);
        if (t == 0) return const SizedBox(width: double.infinity);
        return ClipRect(
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: t,
            child: Opacity(
              opacity: t,
              child: _reduceMotion
                  ? child
                  : Transform.scale(
                      scale: 0.96 + 0.04 * t,
                      alignment: Alignment.bottomCenter,
                      child: child,
                    ),
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: GlassSurface(
          borderRadius: BorderRadius.circular(20),
          child: AnimatedSize(
            duration: _reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.bottomCenter,
                children: [...previous, ?current],
              ),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: _reduceMotion
                    ? child
                    : ScaleTransition(
                        scale: Tween(begin: 0.97, end: 1.0).animate(animation),
                        child: child,
                      ),
              ),
              child: widget.thanked
                  ? const _ThanksContent(key: ValueKey('thanks'))
                  : _AskContent(
                      key: const ValueKey('ask'),
                      onRate: widget.onRate,
                      onDismiss: widget.onDismiss,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AskContent extends StatelessWidget {
  final ValueChanged<AiRating> onRate;
  final VoidCallback onDismiss;

  const _AskContent({super.key, required this.onRate, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.aiRatingQuestion,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.1,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              PressFeedback(
                child: IconButton(
                  onPressed: onDismiss,
                  tooltip: l10n.aiRatingDismiss,
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  color: colorScheme.onSurfaceVariant,
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                for (final (rating, icon, label) in [
                  (
                    AiRating.bad,
                    Icons.sentiment_dissatisfied_rounded,
                    l10n.aiRatingBad,
                  ),
                  (
                    AiRating.fine,
                    Icons.sentiment_neutral_rounded,
                    l10n.aiRatingFine,
                  ),
                  (
                    AiRating.great,
                    Icons.sentiment_very_satisfied_rounded,
                    l10n.aiRatingGreat,
                  ),
                ]) ...[
                  if (rating != AiRating.bad) const SizedBox(width: 8),
                  Expanded(
                    child: _RatingChip(
                      icon: icon,
                      label: label,
                      onTap: () => onRate(rating),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One Bad / Fine / Great choice. Dips and ticks on touch-down (§1, §13 —
/// the haptic lands on the same frame as the visual press), commits on
/// release.
class _RatingChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _RatingChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Listener(
      onPointerDown: (_) => HapticsService.tap(),
      child: PressFeedback(
        child: Material(
          color: colorScheme.surface.withValues(alpha: 0.55),
          shape: StadiumBorder(
            side: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 40,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 18, color: colorScheme.primary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThanksContent extends StatelessWidget {
  const _ThanksContent({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(
            Icons.check_circle_rounded,
            size: 22,
            color: colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.aiRatingThanks,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.1,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.aiRatingThanksSubtitle,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
