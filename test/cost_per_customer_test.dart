// test/cost_per_customer_test.dart
//
// A venue's cost per customer comes from its saved avg_cost_per_customer
// range (falling back to its price tier), and the price filter's four
// options match on the middle of that range.
import 'package:flutter_test/flutter_test.dart';
import 'package:booki/core/utils/price_tiers.dart';
import 'package:booki/features/venues/data/venue_model.dart';

Venue _venue({String? tier, num? min, num? max}) => Venue.fromJson({
  'id': 'v',
  'title': 'Venue',
  'primary_category': 'restaurant',
  'price_tier': tier,
  'avg_cost_per_customer_min': min,
  'avg_cost_per_customer_max': max,
  'rating_avg': 0,
  'rating_count': 0,
  'cuisines': <String>[],
});

void main() {
  group('Venue.costRange', () {
    test('uses the saved range over the price tier', () {
      final venue = _venue(tier: 'upscale', min: 20, max: 30);
      expect(venue.costRange, (min: 20.0, max: 30.0));
      expect(venue.costPerCustomer, 25);
    });

    test('falls back to the price tier when nothing is saved', () {
      final venue = _venue(tier: 'moderate');
      expect(venue.costRange, (min: 25.0, max: 50.0));
      expect(venue.costPerCustomer, 37.5);
    });

    test('is null with neither a saved range nor a tier', () {
      expect(_venue().costRange, isNull);
      expect(_venue().costPerCustomer, isNull);
    });
  });

  group('CostBracket', () {
    test('each tier lands in the bracket its range suggests', () {
      double mid(String tier) => _venue(tier: tier).costPerCustomer!;
      expect(CostBracket.under25.contains(mid('budget')), isTrue);
      expect(CostBracket.under25.contains(mid('moderate')), isFalse);
      expect(CostBracket.under50.contains(mid('moderate')), isTrue);
      expect(CostBracket.under75.contains(mid('upscale')), isTrue);
      expect(CostBracket.under75.contains(mid('luxury')), isFalse);
      expect(CostBracket.over75.contains(mid('luxury')), isTrue);
    });

    test('limits are inclusive below and exclusive for 75+', () {
      expect(CostBracket.under50.contains(50), isTrue);
      expect(CostBracket.under50.contains(50.5), isFalse);
      expect(CostBracket.over75.contains(75), isFalse);
      expect(CostBracket.over75.contains(75.5), isTrue);
    });

    test('the "under" brackets nest', () {
      expect(CostBracket.under50.contains(20), isTrue);
      expect(CostBracket.under75.contains(20), isTrue);
    });
  });

  group('costRangeText', () {
    test('formats whole and fractional amounts', () {
      expect(costRangeText(25, 50), '25–50');
      expect(costRangeText(30, 30), '30');
      expect(costRangeText(12.5, 20), '12.5–20');
    });
  });
}
