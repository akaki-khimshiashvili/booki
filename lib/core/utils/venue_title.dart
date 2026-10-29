// lib/core/utils/venue_title.dart

/// A venue's name in [languageCode], from a `venues` row (or embed) that
/// carries `title_en` / `title_ka`: the other language when that one is
/// empty, then `title` (the fallback name the database keeps in step).
/// The RPCs that take `lang` (get_venues, get_venue_detail, ...) already
/// do this server-side; this is for plain table selects.
String localizedVenueTitle(
  Map<String, dynamic>? row,
  String languageCode, {
  String fallback = '',
}) {
  String? clean(Object? value) {
    final text = (value as String?)?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  if (row == null) return fallback;
  final en = clean(row['title_en']);
  final ka = clean(row['title_ka']);
  final preferred = languageCode == 'ka' ? (ka ?? en) : (en ?? ka);
  return preferred ?? clean(row['title']) ?? fallback;
}
