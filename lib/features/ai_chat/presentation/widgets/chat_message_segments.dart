// lib/features/ai_chat/presentation/widgets/chat_message_segments.dart
import '../../data/chat_models.dart';

/// One piece of an assistant bubble's body: either a block of prose (with
/// an optional [title] — the venue's own name, shown as a heading above the
/// text when this block is specifically that venue's description) or a
/// single venue whose card should render right there, full bubble width.
/// [text]/[title] and [venue] are never both set on the same segment.
class ChatMessageSegment {
  final String? text;
  final String? title;
  final RecommendedVenue? venue;

  const ChatMessageSegment.text(String this.text, {this.title}) : venue = null;
  const ChatMessageSegment.venue(RecommendedVenue this.venue)
    : text = null,
      title = null;
}

// The literal separator BookiAI is instructed (see ai-chat's system prompt)
// to place between consecutive venue paragraphs — never shown to the diner,
// just a seam the app splits on. Matched loosely (optional surrounding
// markdown/whitespace, case-insensitive) since a model occasionally
// decorates a literal it was told to reproduce exactly.
final RegExp _venueMarker = RegExp(
  r'[\s\n]*\**\s*§\s*NEXTVENUE\s*§\s*\**[\s\n]*',
  caseSensitive: false,
);

final RegExp _blankLine = RegExp(r'\n\s*\n+');

List<String> _paragraphsFrom(String text, RegExp splitter) {
  return text
      .split(splitter)
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
}

/// Splits an assistant reply into title-plus-description-then-widget
/// segments so the bubble can render each recommended venue's own name as
/// a heading, its paragraph right below that, and then its own full-width
/// card — restaurant by restaurant — rather than one block of text
/// followed by a detached strip of cards. The venue's name comes straight
/// from [venues] (the app already knows it precisely, in order), not from
/// anything GPT has to type out itself.
///
/// Tries the explicit `§NEXTVENUE§` marker first (the primary, reliable
/// format GPT is instructed to use), then falls back to a blank-line split
/// in case the marker got dropped but paragraph breaks survived. A split is
/// only accepted when its paragraph count exactly matches the venue count
/// (pairing paragraph `i` with `venues[i]` in order) or is exactly one more
/// than the venue count — that extra trailing paragraph is the closing
/// "want something different?" follow-up ai-chat appends after every
/// venue's text (see its `followUp` field), meant to read after all the
/// cards rather than glued onto the last one, so it becomes a final,
/// title-less text segment with no card of its own. If neither lines up,
/// that's treated as a signal the model didn't follow the format rather
/// than a reason to guess: the app falls back to the reply as one plain,
/// title-less block, followed by every venue's card stacked full-width
/// underneath it, so a description is never misattributed to the wrong
/// restaurant.
List<ChatMessageSegment> buildChatMessageSegments(
  String text,
  List<RecommendedVenue> venues,
) {
  if (venues.isEmpty) {
    return [ChatMessageSegment.text(text)];
  }

  for (final splitter in [_venueMarker, _blankLine]) {
    final paragraphs = _paragraphsFrom(text, splitter);
    if (paragraphs.length == venues.length ||
        paragraphs.length == venues.length + 1) {
      return [
        for (var i = 0; i < venues.length; i++) ...[
          ChatMessageSegment.text(paragraphs[i], title: venues[i].title),
          ChatMessageSegment.venue(venues[i]),
        ],
        if (paragraphs.length == venues.length + 1)
          ChatMessageSegment.text(paragraphs[venues.length]),
      ];
    }
  }

  final trimmed = text.replaceAll(_venueMarker, ' ').trim();
  return [
    if (trimmed.isNotEmpty) ChatMessageSegment.text(trimmed),
    for (final v in venues) ChatMessageSegment.venue(v),
  ];
}
