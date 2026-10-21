// test/responsive_scale_test.dart
//
// ResponsiveScale draws the whole app in proportion to the screen width,
// so a 360dp phone (Samsung S20) sees the design layout slightly smaller
// and a tablet slightly larger. These pin down the factor at the edges and
// check the app's real controls still lay out without overflow on each
// class of device.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booki/core/widgets/app_bottom_nav.dart';
import 'package:booki/core/widgets/filter_chips.dart';
import 'package:booki/core/widgets/responsive_scale.dart';

void main() {
  group('scaleFor', () {
    test('is 1 at the design width', () {
      expect(ResponsiveScale.scaleFor(ResponsiveScale.designWidth), 1);
    });

    test('shrinks a 360dp phone in proportion', () {
      expect(
        ResponsiveScale.scaleFor(360),
        closeTo(360 / ResponsiveScale.designWidth, 1e-9),
      );
    });

    test('never shrinks past minScale or grows past maxScale', () {
      expect(ResponsiveScale.scaleFor(240), ResponsiveScale.minScale);
      expect(ResponsiveScale.scaleFor(1200), ResponsiveScale.maxScale);
    });
  });

  final sizes = <String, Size>{
    'small phone (320dp)': const Size(320, 568),
    'Samsung S20 (360dp)': const Size(360, 800),
    'design phone (411dp)': const Size(411, 914),
    'large phone (430dp)': const Size(430, 932),
    'tablet (800dp)': const Size(800, 1280),
  };

  for (final entry in sizes.entries) {
    testWidgets('lays out the virtual screen on ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      late Size seenSize;
      late double seenTextScale;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => ResponsiveScale(child: child!),
          home: Builder(
            builder: (context) {
              seenSize = MediaQuery.sizeOf(context);
              seenTextScale = MediaQuery.textScalerOf(context).scale(1);
              return Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      PillTabBar(
                        labels: const ['სამზარეულო', 'მომხმარებლის სახელი'],
                        icons: const [Icons.restaurant_menu, Icons.map],
                        activeIndex: 0,
                        onChanged: (_) {},
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final label in const [
                            'ხმელთაშუა ზღვის',
                            'საცხობი და დესერტები',
                            'ზღვის პროდუქტები',
                          ])
                            FilterOptionChip(
                              label: label,
                              icon: Icons.restaurant,
                              selected: false,
                              onTap: () {},
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                bottomNavigationBar: AppBottomNav(
                  currentIndex: 0,
                  onTap: (_) {},
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();

      final scale = ResponsiveScale.scaleFor(entry.value.width);
      expect(seenSize.width, closeTo(entry.value.width / scale, 0.01));
      expect(seenTextScale, ResponsiveScale.maxTextScale);
      expect(tester.takeException(), isNull);
    });
  }
}
