// lib/core/utils/price_tiers.dart

/// Spend per guest (GEL) for each `venues.price_tier` value. A venue's own
/// `avg_cost_per_customer_min`/`_max` always wins (see Venue.costRange);
/// this is only the fallback for a venue that has none saved, and the
/// values those columns were first filled from.
const priceTierRanges = <String, ({int min, int max})>{
  'budget': (min: 10, max: 25),
  'moderate': (min: 25, max: 50),
  'upscale': (min: 50, max: 75),
  'luxury': (min: 75, max: 120),
};

/// "25–50", or "30" when min and max match — the bare number range, with
/// no currency, so callers can wrap it in the localized GEL/₾ label.
String costRangeText(double min, double max) {
  String amount(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);
  return min == max ? amount(min) : '${amount(min)}–${amount(max)}';
}

/// The filter sheet's "price per person" options. Single-choice: they
/// nest (anything under 25 is also under 50), so picking two at once
/// would mean nothing more than the wider one. A venue's cost per
/// customer is the middle of its range (Venue.costPerCustomer).
enum CostBracket {
  under25(25),
  under50(50),
  under75(75),
  over75(75);

  const CostBracket(this.limit);

  /// The GEL amount in the option's label.
  final int limit;

  bool contains(double costPerCustomer) =>
      this == over75 ? costPerCustomer > limit : costPerCustomer <= limit;
}
