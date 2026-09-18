// test/app_bottom_nav_responsive_test.dart
//
// The floating nav bar renders on every authenticated screen, so it's
// worth the same cross-width guarantee as the interest picker — no
// overflow from the smallest supported phone up through tablet widths,
// now that it carries 5 tabs (Home, Favorites, Offers, Bookings, Settings)
// instead of 4.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booki/core/widgets/app_bottom_nav.dart';

Widget _harness() {
  return MaterialApp(
    home: Scaffold(
      bottomNavigationBar: AppBottomNav(currentIndex: 0, onTap: (_) {}),
    ),
  );
}

void main() {
  final sizes = <String, Size>{
    'small phone (iPhone SE / 320dp-class Android)': const Size(320, 568),
    'medium phone (iPhone 12/13/14)': const Size(390, 844),
    'large phone (Pro Max / large Android)': const Size(430, 932),
    'tablet / unfolded': const Size(768, 1024),
  };

  for (final entry in sizes.entries) {
    testWidgets('no overflow on ${entry.key} (${entry.value})', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_harness());
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  }
}
