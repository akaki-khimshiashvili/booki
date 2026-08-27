// lib/features/ai_chat/presentation/widgets/chat_formatted_text.dart
import 'package:flutter/material.dart';

final RegExp _bulletLine = RegExp(r'^[-•]\s+');
final RegExp _boldSpan = RegExp(r'\*\*(.+?)\*\*');

/// Renders BookiAI's reply text with the one small slice of markdown the
/// system prompt actually asks for and this parses by hand (see ai-chat's
/// formatting rules) — **bold** spans and "- " bullet lines — instead of
/// pulling in a full markdown package for a chat bubble that only ever
/// needs two lightweight affordances.
///
/// Styled to feel like it came from the same warm, playful voice as
/// BookiAI's writing, not a plain-serious document: bold spans pick up the
/// app's own green accent rather than just going heavier in the same grey,
/// and bullet points live inside a soft tinted little card of their own —
/// a friendly highlight, not a flat list of dashes. Anything else GPT
/// might slip in (headers, numbered lists, links) just prints as literal
/// characters, same as plain [Text] would.
class ChatFormattedText extends StatelessWidget {
  final String text;
  final TextStyle? style;

  const ChatFormattedText({super.key, required this.text, this.style});

  @override
  Widget build(BuildContext context) {
    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    final accentColor = Theme.of(context).colorScheme.primary;
    final lines = text.split('\n');
    final blocks = <Widget>[];
    var i = 0;

    while (i < lines.length) {
      final trimmed = lines[i].trimLeft();

      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      if (_bulletLine.hasMatch(trimmed)) {
        final items = <String>[];
        while (i < lines.length && _bulletLine.hasMatch(lines[i].trimLeft())) {
          items.add(lines[i].trimLeft().replaceFirst(_bulletLine, ''));
          i++;
        }
        if (blocks.isNotEmpty) blocks.add(const SizedBox(height: 8));
        blocks.add(
          _BulletList(
            items: items,
            baseStyle: baseStyle,
            accentColor: accentColor,
          ),
        );
        continue;
      }

      final paragraphLines = <String>[];
      while (i < lines.length &&
          lines[i].trim().isNotEmpty &&
          !_bulletLine.hasMatch(lines[i].trimLeft())) {
        paragraphLines.add(lines[i]);
        i++;
      }
      if (blocks.isNotEmpty) blocks.add(const SizedBox(height: 8));
      blocks.add(
        Text.rich(
          TextSpan(
            children: _parseBoldSpans(
              paragraphLines.join('\n'),
              baseStyle,
              accentColor,
            ),
          ),
        ),
      );
    }

    if (blocks.isEmpty) {
      return Text(text, style: baseStyle);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }
}

/// A little tinted card around a run of bullet points — a soft wash of the
/// app's own accent color behind a round accent dot per line, so a list of
/// dishes or features reads as a small friendly highlight rather than a
/// flat, monotonous row of dashes.
class _BulletList extends StatelessWidget {
  final List<String> items;
  final TextStyle baseStyle;
  final Color accentColor;

  const _BulletList({
    required this.items,
    required this.baseStyle,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6, right: 9),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: _parseBoldSpans(
                          items[i],
                          baseStyle.copyWith(fontWeight: FontWeight.w500),
                          accentColor,
                        ),
                      ),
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

List<InlineSpan> _parseBoldSpans(
  String text,
  TextStyle baseStyle,
  Color accentColor,
) {
  final spans = <InlineSpan>[];
  var cursor = 0;
  for (final match in _boldSpan.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(
        TextSpan(text: text.substring(cursor, match.start), style: baseStyle),
      );
    }
    spans.add(
      TextSpan(
        text: match.group(1),
        style: baseStyle.copyWith(
          fontWeight: FontWeight.w700,
          color: accentColor,
        ),
      ),
    );
    cursor = match.end;
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor), style: baseStyle));
  }
  return spans;
}
