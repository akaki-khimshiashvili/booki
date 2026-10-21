// lib/core/utils/open_status.dart
import '../../l10n/generated/app_localizations.dart';

class OpenStatusInfo {
  final bool isOpen;
  final String label;

  OpenStatusInfo({required this.isOpen, required this.label});
}

/// "On [day]" for each day, 0 = Sunday .. 6 = Saturday (the database's
/// numbering). Georgian needs the dative form here ("ორშაბათს"), not the
/// bare day name, which is why these are their own strings.
String _onWeekday(AppLocalizations l10n, int day) => switch (day) {
  0 => l10n.weekdayOnSunday,
  1 => l10n.weekdayOnMonday,
  2 => l10n.weekdayOnTuesday,
  3 => l10n.weekdayOnWednesday,
  4 => l10n.weekdayOnThursday,
  5 => l10n.weekdayOnFriday,
  _ => l10n.weekdayOnSaturday,
};

OpenStatusInfo getOpenStatusInfo(
  AppLocalizations l10n, {
  required bool isOpen,
  int? nextOpenDay,
  String? nextOpenTime,
}) {
  if (isOpen) {
    return OpenStatusInfo(isOpen: true, label: l10n.openNowLabel);
  }

  if (nextOpenDay == null || nextOpenTime == null) {
    return OpenStatusInfo(isOpen: false, label: l10n.closedLabel);
  }

  final formattedTime = formatClockTime(l10n, nextOpenTime);
  final now = DateTime.now();
  final todayDow =
      (now.weekday % 7); // Dart: Mon=1..Sun=7 -> convert to 0=Sun..6=Sat

  if (nextOpenDay == todayDow) {
    return OpenStatusInfo(
      isOpen: false,
      label: l10n.opensTodayAt(formattedTime),
    );
  }

  final tomorrowDow = (todayDow + 1) % 7;
  if (nextOpenDay == tomorrowDow) {
    return OpenStatusInfo(
      isOpen: false,
      label: l10n.opensTomorrowAt(formattedTime),
    );
  }

  return OpenStatusInfo(
    isOpen: false,
    label: l10n.opensOnDayAt(_onWeekday(l10n, nextOpenDay), formattedTime),
  );
}

/// Formats "09:00:00" (24h, from Postgres) the way the diner's language
/// reads clock times: "9:00 AM" in English, "09:00" in Georgian, where the
/// 24-hour clock is the norm. The underlying data stays in Tbilisi local
/// time (Asia/Tbilisi) as computed server-side.
String formatClockTime(AppLocalizations l10n, String rawTime) {
  final parts = rawTime.split(':');
  if (parts.length < 2) return rawTime;

  var hour = int.tryParse(parts[0]) ?? 0;
  final minute = parts[1];
  if (l10n.localeName == 'ka') {
    return '${hour.toString().padLeft(2, '0')}:$minute';
  }

  final period = hour >= 12 ? 'PM' : 'AM';
  hour = hour % 12;
  if (hour == 0) hour = 12;

  return '$hour:$minute $period';
}
