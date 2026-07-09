// lib/core/utils/text_formatting.dart
String formatEnumLabel(String value) {
  return value
      .split('_')
      .where((word) => word.isNotEmpty)
      .map((word) => word[0].toUpperCase() + word.substring(1))
      .join(' ');
}
