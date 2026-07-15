// lib/core/utils/open_status.dart
class OpenStatusInfo {
  final bool isOpen;
  final String label;

  OpenStatusInfo({required this.isOpen, required this.label});
}

const _dayNames = [
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
];

OpenStatusInfo getOpenStatusInfo({
  required bool isOpen,
  int? nextOpenDay,
  String? nextOpenTime,
}) {
  if (isOpen) {
    return OpenStatusInfo(isOpen: true, label: 'Open now');
  }

  if (nextOpenDay == null || nextOpenTime == null) {
    return OpenStatusInfo(isOpen: false, label: 'Closed');
  }

  final formattedTime = _formatTime(nextOpenTime);
  final now = DateTime.now();
  final todayDow =
      (now.weekday % 7); // Dart: Mon=1..Sun=7 -> convert to 0=Sun..6=Sat

  if (nextOpenDay == todayDow) {
    return OpenStatusInfo(
      isOpen: false,
      label: 'Opens today at $formattedTime',
    );
  }

  final tomorrowDow = (todayDow + 1) % 7;
  if (nextOpenDay == tomorrowDow) {
    return OpenStatusInfo(
      isOpen: false,
      label: 'Opens tomorrow at $formattedTime',
    );
  }

  return OpenStatusInfo(
    isOpen: false,
    label: 'Opens ${_dayNames[nextOpenDay]} at $formattedTime',
  );
}

/// Converts "09:00:00" (24h, from Postgres) into a clean 12h display,
/// e.g. "9:00 AM" — matches how times are conventionally read aloud,
/// while the underlying data stays in Tbilisi local time (Asia/Tbilisi)
/// as computed server-side.
String _formatTime(String rawTime) {
  final parts = rawTime.split(':');
  if (parts.length < 2) return rawTime;

  var hour = int.tryParse(parts[0]) ?? 0;
  final minute = parts[1];
  final period = hour >= 12 ? 'PM' : 'AM';

  hour = hour % 12;
  if (hour == 0) hour = 12;

  return '$hour:$minute $period';
}
