// lib/core/utils/html_text.dart
final _tagPattern = RegExp(r'<[^>]*>');
final _blockBreakPattern = RegExp(
  r'</(div|p|br|li)\s*>|<(br)\s*/?>',
  caseSensitive: false,
);
final _whitespacePattern = RegExp(r'[ \t]+');
final _blankLinesPattern = RegExp(r'\n{3,}');

/// Renders a snippet of the app's simple offer-description HTML (bold/div/
/// br — no images, tables, or nested rich content) down to plain text, for
/// contexts that show a one- or two-line preview rather than the full
/// formatted description. Block-level tags become line breaks so
/// paragraphs don't run into each other once the markup is stripped.
String stripHtmlToText(String html) {
  final withBreaks = html.replaceAll(_blockBreakPattern, '\n');
  final withoutTags = withBreaks.replaceAll(_tagPattern, '');
  final unescaped = withoutTags
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'");
  return unescaped
      .replaceAll(_whitespacePattern, ' ')
      .replaceAll(_blankLinesPattern, '\n\n')
      .trim();
}
