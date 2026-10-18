final RegExp _venueMarker = RegExp(
  r'\s*§\s*NEXTVENUE\s*§\s*',
  caseSensitive: false,
);

class CopyableChatMessage {
  final bool isUser;
  final String text;
  final List<String> venueTitles;

  const CopyableChatMessage({
    required this.isUser,
    required this.text,
    this.venueTitles = const [],
  });
}

String visibleChatMessageText(String text, List<String> venueTitles) {
  if (venueTitles.isEmpty) return text.trim();
  final sections = text
      .split(_venueMarker)
      .map((section) => section.trim())
      .where((section) => section.isNotEmpty)
      .toList();
  if (sections.length != venueTitles.length &&
      sections.length != venueTitles.length + 1) {
    return text.replaceAll(_venueMarker, '\n\n').trim();
  }
  return [
    for (var index = 0; index < venueTitles.length; index++)
      '${venueTitles[index]}\n${sections[index]}',
    if (sections.length > venueTitles.length) sections.last,
  ].join('\n\n');
}

String buildChatTranscript(
  Iterable<CopyableChatMessage> messages, {
  required String userLabel,
  required String assistantLabel,
}) {
  return messages
      .map((message) {
        final label = message.isUser ? userLabel : assistantLabel;
        return '$label:\n${visibleChatMessageText(message.text, message.venueTitles)}';
      })
      .join('\n\n');
}
