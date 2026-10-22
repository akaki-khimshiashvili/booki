// test/quick_filter_chip_row_test.dart
//
// QuickFilterChipRow: a picked chip moves to the front (latest pick
// first), and a chip that's turned off goes back to its own place.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booki/core/widgets/filter_chips.dart';

const _labels = ['Top rated', 'Asian', 'Vegan', 'Sushi', 'Pizza'];

class _Harness extends StatefulWidget {
  const _Harness();

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  final _selected = <String>{};

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: QuickFilterChipRow(
          items: [
            for (final label in _labels)
              QuickFilterChipItem(
                id: label,
                selected: _selected.contains(label),
                chip: FilterOptionChip(
                  label: label,
                  selected: _selected.contains(label),
                  onTap: () => setState(() {
                    _selected.contains(label)
                        ? _selected.remove(label)
                        : _selected.add(label);
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Labels in the order they're drawn, left to right.
List<String> _drawnOrder(WidgetTester tester) {
  final lefts = {
    for (final label in _labels) label: tester.getTopLeft(find.text(label)).dx,
  };
  return _labels.toList()..sort((a, b) => lefts[a]!.compareTo(lefts[b]!));
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  Future<void> pump(WidgetTester tester) async {
    // Wide enough that every chip is on screen to tap.
    tester.view.physicalSize = const Size(1400, 200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const _Harness());
    await tester.pumpAndSettle();
  }

  testWidgets('a picked chip moves to the front', (tester) async {
    await pump(tester);
    expect(_drawnOrder(tester), _labels);

    await _tap(tester, 'Vegan');
    expect(_drawnOrder(tester), [
      'Vegan',
      'Top rated',
      'Asian',
      'Sushi',
      'Pizza',
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the latest pick goes first', (tester) async {
    await pump(tester);

    await _tap(tester, 'Vegan');
    await _tap(tester, 'Pizza');
    expect(_drawnOrder(tester), [
      'Pizza',
      'Vegan',
      'Top rated',
      'Asian',
      'Sushi',
    ]);
  });

  testWidgets('an unpicked chip returns to its own place', (tester) async {
    await pump(tester);

    await _tap(tester, 'Vegan');
    await _tap(tester, 'Pizza');
    await _tap(tester, 'Vegan');
    expect(_drawnOrder(tester), [
      'Pizza',
      'Top rated',
      'Asian',
      'Vegan',
      'Sushi',
    ]);

    await _tap(tester, 'Pizza');
    expect(_drawnOrder(tester), _labels);
  });

  testWidgets('the moved chip slides rather than jumping', (tester) async {
    await pump(tester);
    final before = tester.getTopLeft(find.text('Vegan')).dx;

    await tester.tap(find.text('Vegan'));
    await tester.pump(); // rebuild in the new order
    await tester.pump(); // post-frame: slide starts from the old spot
    final start = tester.getTopLeft(find.text('Vegan')).dx;
    expect(start, closeTo(before, 1));

    await tester.pumpAndSettle();
    final end = tester.getTopLeft(find.text('Vegan')).dx;
    expect(end, lessThan(before));
  });
}
