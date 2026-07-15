// lib/features/venues/presentation/widgets/social_contact_button.dart
import 'package:flutter/material.dart';

class SocialContactButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color brandColor;
  final VoidCallback onTap;

  const SocialContactButton({
    super.key,
    required this.icon,
    required this.label,
    required this.brandColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: brandColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: brandColor.withValues(alpha: 0.25),
                  width: 1,
                ),
              ),
              child: Icon(icon, color: brandColor, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
