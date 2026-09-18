// lib/features/ai_chat/presentation/widgets/typing_indicator.dart
import 'package:flutter/material.dart';

import 'chef_bot_avatar.dart';

class ChefThinkingIndicator extends StatefulWidget {
  const ChefThinkingIndicator({super.key});

  @override
  State<ChefThinkingIndicator> createState() => _ChefThinkingIndicatorState();
}

class _ChefThinkingIndicatorState extends State<ChefThinkingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A slow looping oscillation is exactly the pattern apple-design §14
    // calls out to avoid under reduced motion — freeze on a settled,
    // evenly-lit frame instead. It's still an ongoing status cue via the
    // bubble shape and dots themselves, just without the bounce.
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avatarSize = MediaQuery.sizeOf(context).width < 360 ? 40.0 : 48.0;

    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ChefBotAvatar(state: ChefBotState.thinking, size: avatarSize),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHigh,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(4),
                  bottomRight: Radius.circular(16),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (index) {
                  return AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      // Each dot's bounce is offset from the others, creating
                      // the classic "wave" typing effect rather than all
                      // three dots moving in unison.
                      final delay = index * 0.2;
                      final progress = (_controller.value - delay) % 1.0;
                      final bounce = progress < 0
                          ? 0.0
                          : (progress < 0.5
                                ? progress * 2
                                : (1 - progress) * 2);

                      return Padding(
                        padding: EdgeInsets.only(right: index < 2 ? 5 : 0),
                        child: Transform.translate(
                          offset: Offset(0, -4 * bounce),
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.4 + (0.6 * bounce)),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
