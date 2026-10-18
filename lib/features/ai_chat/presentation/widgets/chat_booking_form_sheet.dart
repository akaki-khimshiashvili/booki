// lib/features/ai_chat/presentation/widgets/chat_booking_form_sheet.dart
import 'package:flutter/material.dart';

import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/tbilisi_time.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/chat_models.dart';

/// What the diner filled in on the booking form. [time] is "now" or a
/// same-day "HH:MM" (Georgia time); [seatPreference] is one of the backend's
/// seat types, or null for "no preference".
class ChatBookingFormResult {
  final int partySize;
  final String time;
  final String? seatPreference;
  final String? note;

  const ChatBookingFormResult({
    required this.partySize,
    required this.time,
    this.seatPreference,
    this.note,
  });
}

/// The chat message a submitted form is sent as — what the diner sees they
/// asked for, in their own language.
String chatBookingMessage(
  AppLocalizations l10n,
  String venueTitle,
  ChatBookingFormResult form,
) {
  final text = StringBuffer(l10n.bookFormMessage(venueTitle, form.partySize));
  text.write(
    form.time == 'now'
        ? l10n.bookFormMessageNow
        : l10n.bookFormMessageAt(form.time),
  );
  if (form.seatPreference != null) {
    text.write(
      l10n.bookFormMessageSeat(chatSeatLabel(l10n, form.seatPreference!)),
    );
  }
  if (form.note != null) text.write(l10n.bookFormMessageNote(form.note!));
  return text.toString();
}

/// The structured request the ai-chat backend books from, alongside
/// [chatBookingMessage].
Map<String, dynamic> chatBookingRequest(
  String venueTitle,
  ChatBookingFormResult form,
) => {
  'venueTitle': venueTitle,
  'partySize': form.partySize,
  'time': form.time,
  'seatPreference': ?form.seatPreference,
  'note': ?form.note,
};

/// The sheet either hands back a filled-in form, or asks the caller to open
/// the venue's live seat map instead.
sealed class ChatBookingFormOutcome {
  const ChatBookingFormOutcome();
}

class ChatBookingFormSubmitted extends ChatBookingFormOutcome {
  final ChatBookingFormResult form;
  const ChatBookingFormSubmitted(this.form);
}

class ChatBookingFormOpenLiveSeats extends ChatBookingFormOutcome {
  const ChatBookingFormOpenLiveSeats();
}

/// Opens the booking form for a venue Booki AI suggested. Resolves null when
/// the diner closes it without choosing anything.
Future<ChatBookingFormOutcome?> showChatBookingForm(
  BuildContext context, {
  required String venueTitle,
  required Future<List<BookableSeatShape>> seats,
  int? initialPartySize,
  String? initialTime,
  String? initialSeatPreference,
}) {
  return showModalBottomSheet<ChatBookingFormOutcome>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => ChatBookingFormSheet(
      venueTitle: venueTitle,
      seats: seats,
      initialPartySize: initialPartySize,
      initialTime: initialTime,
      initialSeatPreference: initialSeatPreference,
    ),
  );
}

/// Seat types the backend understands, in the order diners usually think
/// of them. Labels reuse the app's existing seat-type strings.
List<(String, String, IconData)> _seatOptions(AppLocalizations l10n) => [
  ('standard', l10n.seatTypeIndoor, Icons.table_restaurant_rounded),
  ('outdoor', l10n.outdoorLabel, Icons.deck_rounded),
  ('window', l10n.seatTypeWindow, Icons.window_rounded),
  ('bar_counter', l10n.seatTypeBarCounter, Icons.local_bar_rounded),
  ('private_room', l10n.seatTypePrivateRoom, Icons.meeting_room_rounded),
  ('tv', l10n.seatTypeTv, Icons.tv_rounded),
];

/// The label a seat type shows with — also used to phrase the chat message.
String chatSeatLabel(AppLocalizations l10n, String seatType) =>
    _seatOptions(l10n)
        .firstWhere(
          (o) => o.$1 == seatType,
          orElse: () => (seatType, seatType, Icons.chair),
        )
        .$2;

/// A form instead of a blind "book" button: party size and time are
/// required (they decide which table can work), seating and a note are
/// optional. Booki AI then finds the table from exactly these answers.
///
/// apple-design: everything responds on touch-down (press dip + haptic),
/// the common path is one screen with no nested steps (§16 simplicity),
/// "Required" / "Optional" tags say up front what can be skipped, and the
/// submit button stays put — dimmed, with the reason under it — until the
/// form can be sent, instead of appearing or failing on tap.
class ChatBookingFormSheet extends StatefulWidget {
  final String venueTitle;

  /// This venue's bookable tables (types + capacity). Only seating that
  /// exists here AND fits the chosen party size is offered, so a diner can
  /// never ask for a table the venue can't give them.
  final Future<List<BookableSeatShape>> seats;
  final int? initialPartySize;
  final String? initialTime;
  final String? initialSeatPreference;

  const ChatBookingFormSheet({
    super.key,
    required this.venueTitle,
    required this.seats,
    this.initialPartySize,
    this.initialTime,
    this.initialSeatPreference,
  });

  @override
  State<ChatBookingFormSheet> createState() => _ChatBookingFormSheetState();
}

class _ChatBookingFormSheetState extends State<ChatBookingFormSheet> {
  static const _minParty = 1;
  static const _maxParty = 30;

  late int _partySize = (widget.initialPartySize ?? 2).clamp(
    _minParty,
    _maxParty,
  );
  late String? _time = _validInitialTime(widget.initialTime);
  late String? _customTime = _time == 'now' ? null : _time;
  bool _customTimeTooEarly = false;
  late String? _seat = widget.initialSeatPreference;
  final _noteController = TextEditingController();

  /// Null while loading. Empty when the lookup failed — then Booki AI
  /// simply picks, which is always safe.
  List<BookableSeatShape>? _seats;

  @override
  void initState() {
    super.initState();
    widget.seats.then(
      (seats) {
        if (mounted) {
          setState(() {
            _seats = seats;
            if (_seat != null && !_typesFitting(_partySize).contains(_seat)) {
              _seat = null;
            }
          });
        }
      },
      onError: (Object _) {
        if (mounted) setState(() => _seats = const []);
      },
    );
  }

  static String? _validInitialTime(String? value) {
    if (value == 'now') return value;
    return value != null && RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(value)
        ? value
        : null;
  }

  /// Seat types with at least one table that fits [partySize].
  Set<String> _typesFitting(int partySize) => {
    for (final seat in _seats ?? const <BookableSeatShape>[])
      if (seat.fits(partySize)) ...seat.types,
  };

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  /// "Now" plus the next half-hour slots left today, Georgia time.
  List<String> _quickSlots() {
    final now = tbilisiNow();
    final slots = <String>[];
    var minutes = (now.hour * 60 + now.minute) ~/ 30 * 30 + 30;
    while (minutes <= 23 * 60 + 30 && slots.length < 8) {
      final h = (minutes ~/ 60).toString().padLeft(2, '0');
      final m = (minutes % 60).toString().padLeft(2, '0');
      slots.add('$h:$m');
      minutes += 30;
    }
    return slots;
  }

  Future<void> _pickOtherTime() async {
    final now = tbilisiNow();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (now.hour + 1) % 24, minute: 0),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final tooEarly =
        picked.hour * 60 + picked.minute <= now.hour * 60 + now.minute;
    final label =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      _customTimeTooEarly = tooEarly;
      _customTime = tooEarly ? null : label;
      _time = tooEarly ? null : label;
    });
  }

  Widget _seatingSection(AppLocalizations l10n) {
    final seats = _seats;
    final fitting = _typesFitting(_partySize);
    final offered = _seatOptions(
      l10n,
    ).where((o) => fitting.contains(o.$1)).toList();

    final String hint;
    if (seats == null) {
      hint = l10n.bookFormSeatingLoading;
    } else if (seats.isNotEmpty && !seats.any((s) => s.fits(_partySize))) {
      hint = l10n.bookFormSeatingNoFit(_partySize);
    } else if (offered.length >= 2) {
      hint = l10n.bookFormSeatingHint;
    } else if (offered.length == 1) {
      // Only one kind of table: nothing to choose between.
      hint = l10n.bookFormSeatingOnly(offered.single.$2.toLowerCase());
    } else {
      hint = l10n.bookFormSeatingNone;
    }

    return _Section(
      title: l10n.bookFormSeating,
      tag: l10n.bookFormOptional,
      hint: hint,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topLeft,
        child: offered.length < 2
            ? const SizedBox(width: double.infinity)
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (type, label, icon) in offered)
                    _Choice(
                      label: label,
                      icon: icon,
                      selected: _seat == type,
                      // Tapping the selected one again clears it — this
                      // one is optional.
                      onTap: () =>
                          setState(() => _seat = _seat == type ? null : type),
                    ),
                ],
              ),
      ),
    );
  }

  void _submit() {
    if (_time == null) return;
    final note = _noteController.text.trim();
    Navigator.of(context).pop(
      ChatBookingFormSubmitted(
        ChatBookingFormResult(
          partySize: _partySize,
          time: _time!,
          seatPreference: _seat,
          note: note.isEmpty ? null : note,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final slots = _quickSlots();

    return Padding(
      // Lifts the whole sheet above the keyboard while typing the note.
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.bookFormTitle,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.venueTitle,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PressFeedback(
                    child: IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonLabel,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l10n.bookFormIntro,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),

              _Section(
                title: l10n.bookFormPartySize,
                tag: l10n.bookFormRequired,
                required: true,
                child: _PartyStepper(
                  value: _partySize,
                  min: _minParty,
                  max: _maxParty,
                  // Applied to the current value, so rapid taps never read a stale count.
                  onStep: (delta) => setState(() {
                    _partySize = (_partySize + delta).clamp(
                      _minParty,
                      _maxParty,
                    );
                    // A seating choice that no longer fits the party is
                    // dropped rather than silently sent anyway.
                    if (_seat != null &&
                        !_typesFitting(_partySize).contains(_seat)) {
                      _seat = null;
                    }
                  }),
                ),
              ),

              _Section(
                title: l10n.bookFormTime,
                tag: l10n.bookFormRequired,
                required: true,
                hint: _customTimeTooEarly
                    ? l10n.bookFormTimeTooEarly
                    : l10n.bookFormTimeHint,
                hintIsError: _customTimeTooEarly,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Choice(
                      label: l10n.bookFormNow,
                      icon: Icons.bolt_rounded,
                      selected: _time == 'now',
                      onTap: () => setState(() {
                        _time = 'now';
                        _customTimeTooEarly = false;
                      }),
                    ),
                    for (final slot in slots)
                      _Choice(
                        label: slot,
                        selected: _time == slot,
                        onTap: () => setState(() {
                          _time = slot;
                          _customTimeTooEarly = false;
                        }),
                      ),
                    _Choice(
                      label: _customTime != null && !slots.contains(_customTime)
                          ? _customTime!
                          : l10n.bookFormOtherTime,
                      icon: Icons.schedule_rounded,
                      selected:
                          _customTime != null &&
                          _time == _customTime &&
                          !slots.contains(_customTime),
                      onTap: _pickOtherTime,
                    ),
                  ],
                ),
              ),

              _seatingSection(l10n),

              _Section(
                title: l10n.bookFormNote,

                tag: l10n.bookFormOptional,
                child: GlassSurface(
                  borderRadius: BorderRadius.circular(16),
                  child: TextField(
                    controller: _noteController,
                    maxLength: 300,
                    minLines: 1,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    onTapOutside: (_) => FocusScope.of(context).unfocus(),
                    decoration: InputDecoration(
                      hintText: l10n.bookFormNoteHint,
                      counterText: '',
                      filled: false,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 4),
              GlassButton(
                onPressed: _time == null
                    ? null
                    : () {
                        HapticsService.tap();
                        _submit();
                      },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 18),
                    const SizedBox(width: 8),
                    Text(l10n.bookFormSubmit),
                  ],
                ),
              ),
              AnimatedOpacity(
                opacity: _time == null ? 1 : 0,
                duration: const Duration(milliseconds: 150),
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    l10n.bookFormPickTimeFirst,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              PressFeedback(
                child: TextButton.icon(
                  onPressed: () {
                    HapticsService.tap();
                    Navigator.of(
                      context,
                    ).pop(const ChatBookingFormOpenLiveSeats());
                  },
                  icon: const Icon(Icons.event_seat_rounded, size: 18),
                  label: Text(l10n.bookFormLiveSeats),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String tag;
  final bool required;
  final String? hint;
  final bool hintIsError;
  final Widget child;

  const _Section({
    required this.title,
    required this.tag,
    required this.child,
    this.required = false,
    this.hint,
    this.hintIsError = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: required
                      ? colorScheme.primary.withValues(alpha: 0.12)
                      : colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  tag,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: required
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (hint != null) ...[
            const SizedBox(height: 2),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: Text(
                hint!,
                key: ValueKey(hint),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: hintIsError
                      ? colorScheme.error
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// A selectable glass chip — tinted when selected.
class _Choice extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fg = selected ? colorScheme.onPrimary : colorScheme.onSurface;
    return Listener(
      onPointerDown: (_) => HapticsService.tap(),
      child: PressFeedback(
        child: GlassSurface(
          tinted: selected,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 16, color: fg),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        color: fg,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PartyStepper extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onStep;

  const _PartyStepper({
    required this.value,
    required this.min,
    required this.max,
    required this.onStep,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget button(IconData icon, int delta, bool enabled) => Listener(
      onPointerDown: enabled ? (_) => HapticsService.tap() : null,
      child: PressFeedback(
        scale: 0.9,
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.4,
          duration: const Duration(milliseconds: 150),
          child: GlassSurface(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: enabled ? () => onStep(delta) : null,
                child: SizedBox(width: 44, height: 44, child: Icon(icon)),
              ),
            ),
          ),
        ),
      ),
    );

    return Row(
      children: [
        button(Icons.remove_rounded, -1, value > min),
        SizedBox(
          width: 64,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: Text(
              '$value',
              key: ValueKey(value),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        button(Icons.add_rounded, 1, value < max),
      ],
    );
  }
}
