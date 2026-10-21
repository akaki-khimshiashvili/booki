// New reusable widget: lib/core/widgets/open_status_badge.dart
import 'package:flutter/material.dart';
import '../utils/open_status.dart';
import '../../l10n/generated/app_localizations.dart';

class OpenStatusBadge extends StatelessWidget {
  final bool isOpen;
  final int? nextOpenDay;
  final String? nextOpenTime;

  const OpenStatusBadge({
    super.key,
    required this.isOpen,
    this.nextOpenDay,
    this.nextOpenTime,
  });

  @override
  Widget build(BuildContext context) {
    final info = getOpenStatusInfo(
      AppLocalizations.of(context)!,
      isOpen: isOpen,
      nextOpenDay: nextOpenDay,
      nextOpenTime: nextOpenTime,
    );

    final color = info.isOpen
        ? const Color(0xFF3BB273)
        : const Color(0xFFE85D5D);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            info.label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
