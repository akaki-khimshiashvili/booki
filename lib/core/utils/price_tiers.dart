// lib/core/utils/price_tiers.dart

/// Approximate spend per guest (GEL) for each `venues.price_tier` value —
/// shown as a concrete range instead of an abstract "$$$" so diners can
/// tell at a glance what a visit will actually cost them. `max` is null
/// for the open-ended top tier.
const priceTierRanges = <String, ({int min, int? max})>{
  'budget': (min: 10, max: 25),
  'moderate': (min: 25, max: 50),
  'upscale': (min: 50, max: 100),
  'luxury': (min: 100, max: null),
};

/// "10–25", "100+" — the bare number range for [tier], with no currency,
/// so callers can wrap it in the localized GEL/₾ label. Null for an
/// unknown tier.
String? priceTierRangeText(String tier) {
  final range = priceTierRanges[tier];
  if (range == null) return null;
  return range.max == null ? '${range.min}+' : '${range.min}–${range.max}';
}
