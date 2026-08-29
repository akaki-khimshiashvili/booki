// lib/features/ai_chat/presentation/widgets/chat_help_sheet.dart
import 'package:flutter/material.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Opens the "How to use Booki AI" tips sheet — a bottom sheet, matching
/// every other popup this screen opens (the randomizer, the filter
/// sheets), instead of the one-off centered `AlertDialog` this used to be.
/// Tapping an example prompt pops the sheet with that prompt's text — the
/// same contract as [showRandomizerSheet] — so the caller can drop it
/// straight into the composer and send it: a worked example becomes
/// something to try in one tap, not something to read and re-type
/// (apple-design §16 — simplicity: show the common path, one tap away).
Future<String?> showChatHelpSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const ChatHelpSheet(),
  );
}

class ChatHelpSheet extends StatelessWidget {
  const ChatHelpSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final examples = [
      l10n.chatHelpExample1,
      l10n.chatHelpExample2,
      l10n.chatHelpExample3,
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
                Icon(
                  Icons.tips_and_updates_rounded,
                  color: colorScheme.primary,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.chatHelpTitle,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                PressFeedback(
                  child: IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                  ),
                ),
              ],
            ),
            Text(
              l10n.chatHelpIntro,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              l10n.chatHelpExamplesLabel,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            for (final example in examples)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _ExamplePromptCard(
                  text: example,
                  onTap: () {
                    HapticsService.tap();
                    Navigator.of(context).pop(example);
                  },
                ),
              ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.explore_outlined,
                  size: 16,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.chatHelpOutro,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            GlassButton(
              height: 48,
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.gotIt),
            ),
          ],
        ),
      ),
    );
  }
}

/// One tappable example prompt — a neutral glass card (not the accent
/// [GlassButton] treatment; these are suggestions to explore, not the
/// sheet's single climactic action) with a trailing arrow hinting that a
/// tap sends you somewhere, not just previews text.
class _ExamplePromptCard extends StatelessWidget {
  final String text;
  final VoidCallback onTap;

  const _ExamplePromptCard({required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return PressFeedback(
      scale: 0.98,
      child: GlassSurface(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w500,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: colorScheme.onSurfaceVariant,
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
