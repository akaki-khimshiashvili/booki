import 'package:booki/features/venues/data/venue_detail_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  VenueDish dish({
    String? nameKa,
    String? description,
    String? descriptionKa,
  }) => VenueDish(
    id: 'd1',
    name: 'Khinkali',
    nameKa: nameKa,
    description: description,
    descriptionKa: descriptionKa,
    sortOrder: 0,
  );

  group('VenueDish', () {
    test('shows the name in the app language', () {
      final d = dish(nameKa: 'ხინკალი');
      expect(d.nameIn('en'), 'Khinkali');
      expect(d.nameIn('ka'), 'ხინკალი');
    });

    test('falls back to English when there is no Georgian yet', () {
      expect(dish().nameIn('ka'), 'Khinkali');
      expect(dish(nameKa: '  ').nameIn('ka'), 'Khinkali');
      expect(dish(description: 'Dumplings').descriptionIn('ka'), 'Dumplings');
      expect(dish().descriptionIn('en'), isNull);
    });

    test('menu search matches either language', () {
      final d = dish(
        nameKa: 'ხინკალი',
        description: 'Meat dumplings',
        descriptionKa: 'ხორცის ხინკალი',
      );
      expect(d.matches('khink'), isTrue);
      expect(d.matches('ხინკ'), isTrue);
      expect(d.matches('ხორცის'), isTrue);
      expect(d.matches('dumpling'), isTrue);
      expect(d.matches('pizza'), isFalse);
    });
  });

  group('VenueDishMatch', () {
    final match = VenueDishMatch(
      venueId: 'v1',
      id: 'd1',
      name: 'Khinkali',
      nameKa: 'ხინკალი',
    );

    test('venue-list search matches either name', () {
      expect(match.matches('khinkali'), isTrue);
      expect(match.matches('ხინკალი'), isTrue);
      expect(match.matches('ხაჭაპური'), isFalse);
    });

    test('card shows the name the diner typed in', () {
      expect(match.nameFor('ხინკ', 'en'), 'ხინკალი');
      expect(match.nameFor('khink', 'ka'), 'Khinkali');
    });

    test('a dish with no Georgian name still matches English only', () {
      final englishOnly = VenueDishMatch(
        venueId: 'v1',
        id: 'd2',
        name: 'Lobio',
      );
      expect(englishOnly.matches('lobio'), isTrue);
      expect(englishOnly.matches('ლობიო'), isFalse);
      expect(englishOnly.nameFor('lobio', 'ka'), 'Lobio');
    });
  });
}
