import 'package:booki/features/booking/presentation/widgets/seat_detail_sheet.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _times = <DateTime?>[
  null,
  DateTime(2026, 10, 26, 18),
  DateTime(2026, 10, 26, 18, 30),
  DateTime(2026, 10, 26, 19),
];

/// Stands in for SeatDetailSheet: owns the picked time, feeds it back
/// into the picker, and setStates whenever the picker reports a change --
/// the same loop the sheet runs.
class _Host extends StatefulWidget {
  const _Host();

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  DateTime? picked;
  int selectCalls = 0;

  /// What the sheet does a frame after opening with a time from chat.
  void selectFromParent(DateTime? time) => setState(() => picked = time);

  @override
  Widget build(BuildContext context) {
    return TimeSlotPicker(
      times: _times,
      selected: picked,
      onSelect: (t) => setState(() {
        selectCalls++;
        picked = t;
      }),
    );
  }
}

Widget _app() => const MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: _Host()),
);

void main() {
  // The AI chat's suggested-table card opens the sheet with a time the
  // diner mentioned, and the sheet selects it a frame later. The picker
  // used to scroll the wheel there mid-build, which fired its
  // onSelectedItemChanged straight back into the sheet's setState --
  // "setState() called during build", then duplicate GlobalKeys.
  testWidgets('selecting a time from the parent scrolls the wheel without '
      'calling back during build', (tester) async {
    await tester.pumpWidget(_app());
    final host = tester.state<_HostState>(find.byType(_Host));

    host.selectFromParent(_times[2]);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('18:30'), findsOneWidget);
    final picker = tester.widget<ListWheelScrollView>(
      find.byType(ListWheelScrollView),
    );
    expect(
      (picker.controller! as FixedExtentScrollController).selectedItem,
      2,
    );
    // The parent already knows what it selected; echoing it back would
    // be a redundant rebuild plus a stray haptic tap.
    expect(host.selectCalls, 0);
  });

  testWidgets('scrolling the wheel by hand still reports the new time', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    final host = tester.state<_HostState>(find.byType(_Host));

    await tester.drag(find.byType(ListWheelScrollView), const Offset(0, -40));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(host.picked, _times[1]);
  });
}
