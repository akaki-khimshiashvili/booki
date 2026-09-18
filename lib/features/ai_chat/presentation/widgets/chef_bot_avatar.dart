import 'package:flutter/material.dart';

enum ChefBotState { welcome, thinking, completed }

class ChefBotAvatar extends StatelessWidget {
  const ChefBotAvatar({super.key, required this.state, this.size = 48});

  final ChefBotState state;
  final double size;

  String _assetPath(Brightness brightness) {
    final suffix = brightness == Brightness.light ? '_light' : '';
    return switch (state) {
      ChefBotState.welcome => 'assets/chatbot/chef_welcome$suffix.png',
      ChefBotState.thinking => 'assets/chatbot/chef_thinking$suffix.png',
      ChefBotState.completed => 'assets/chatbot/chef_completed$suffix.png',
    };
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final assetPath = _assetPath(Theme.of(context).brightness);

    return SizedBox(
      width: size,
      height: size,
      child: AnimatedSwitcher(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 180),
        child: Image.asset(
          assetPath,
          key: ValueKey(assetPath),
          fit: BoxFit.contain,
          gaplessPlayback: true,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}
