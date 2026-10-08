import 'dart:async';

import 'package:flutter/material.dart';

class ChatLauncherButton extends StatefulWidget {
  const ChatLauncherButton({
    super.key,
    required this.onPressed,
    required this.promptText,
  });

  final VoidCallback onPressed;
  final String promptText;

  @override
  State<ChatLauncherButton> createState() => _ChatLauncherButtonState();
}

class _ChatLauncherButtonState extends State<ChatLauncherButton>
    with SingleTickerProviderStateMixin {
  static const _visibleDuration = Duration(seconds: 4);

  late final AnimationController _promptController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    reverseDuration: const Duration(milliseconds: 1200),
  );
  late final Animation<double> _promptOpacity = CurvedAnimation(
    parent: _promptController,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeInOut,
  );
  late final Animation<Offset> _promptOffset =
      Tween<Offset>(begin: const Offset(0.18, 0.35), end: Offset.zero).animate(
        CurvedAnimation(parent: _promptController, curve: Curves.easeOutCubic),
      );

  Timer? _hideTimer;
  bool _started = false;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_started) return;
    _started = true;

    if (_reduceMotion) {
      _promptController.value = 1;
    } else {
      _promptController.forward();
    }
    _hideTimer = Timer(_visibleDuration, _dismissPrompt);
  }

  void _dismissPrompt() {
    _hideTimer?.cancel();
    if (!mounted) return;
    if (_reduceMotion) {
      _promptController.value = 0;
    } else {
      _promptController.reverse();
    }
  }

  void _openChat() {
    _dismissPrompt();
    widget.onPressed();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _promptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        AnimatedBuilder(
          animation: _promptController,
          builder: (context, child) {
            if (_promptController.isDismissed) return const SizedBox.shrink();
            return FadeTransition(
              key: const Key('chat-launcher-prompt-fade'),
              opacity: _promptOpacity,
              child: SlideTransition(position: _promptOffset, child: child),
            );
          },
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: colorScheme.surfaceContainerHighest,
              elevation: 5,
              shadowColor: Colors.black.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('chat-launcher-prompt'),
                onTap: _dismissPrompt,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 250),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            widget.promptText,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: colorScheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        FloatingActionButton(
          onPressed: _openChat,
          tooltip: 'Booki AI',
          backgroundColor: colorScheme.primary,
          foregroundColor: Colors.black,
          elevation: 6,
          shape: const CircleBorder(
            side: BorderSide(color: Colors.black, width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Image.asset(
              'assets/chatbot/chef_launcher.png',
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ],
    );
  }
}
