// lib/features/venues/presentation/widgets/venue_social_links.dart
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';

/// One way to reach the venue: a glyph, a short label, where it goes.
class VenueSocialLink {
  final FaIconData icon;
  final String label;
  final Uri uri;

  const VenueSocialLink({
    required this.icon,
    required this.label,
    required this.uri,
  });
}

/// Builds the venue's links in a fixed, familiar order, skipping any it
/// hasn't set. Empty when there's nothing to show.
List<VenueSocialLink> venueSocialLinks({
  String? whatsapp,
  String? instagramUrl,
  String? facebookUrl,
  String? telegramUrl,
  String? websiteUrl,
}) {
  return [
    if (whatsapp != null)
      VenueSocialLink(
        icon: FontAwesomeIcons.whatsapp,
        label: 'WhatsApp',
        uri: Uri.parse('https://wa.me/$whatsapp'),
      ),
    if (instagramUrl != null)
      VenueSocialLink(
        icon: FontAwesomeIcons.instagram,
        label: 'Instagram',
        uri: Uri.parse(instagramUrl),
      ),
    if (facebookUrl != null)
      VenueSocialLink(
        icon: FontAwesomeIcons.facebook,
        label: 'Facebook',
        uri: Uri.parse(facebookUrl),
      ),
    if (telegramUrl != null)
      VenueSocialLink(
        icon: FontAwesomeIcons.telegram,
        label: 'Telegram',
        uri: Uri.parse(telegramUrl),
      ),
    if (websiteUrl != null)
      VenueSocialLink(
        icon: FontAwesomeIcons.globe,
        label: 'Website',
        uri: Uri.parse(websiteUrl),
      ),
  ];
}

/// The venue's socials as one row of equal-width action buttons, the
/// same shape as the action row on an Apple Maps place card. They're all
/// drawn in the app's own accent as "tinted" buttons (a soft accent fill,
/// accent glyph and label), so the row belongs to Booki instead of being
/// five competing brand colors. The brand glyph alone is enough to tell
/// them apart (apple-design §16, familiarity + restraint).
class VenueSocialLinks extends StatelessWidget {
  final List<VenueSocialLink> links;

  const VenueSocialLinks({super.key, required this.links});

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        for (final (i, link) in links.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _SocialTile(link: link)),
        ],
      ],
    );
  }
}

class _SocialTile extends StatelessWidget {
  final VenueSocialLink link;

  const _SocialTile({required this.link});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final accent = colorScheme.primary;

    return Semantics(
      button: true,
      label: link.label,
      child: PressFeedback(
        scale: 0.95,
        child: Material(
          color: Color.alphaBlend(
            accent.withValues(alpha: isDark ? 0.18 : 0.12),
            colorScheme.surface,
          ),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            // Haptic on touch-down, so the feel lands with the press dip
            // rather than after the finger lifts (apple-design §1, §13).
            onTapDown: (_) => HapticsService.tap(),
            onTap: () =>
                launchUrl(link.uri, mode: LaunchMode.externalApplication),
            splashColor: accent.withValues(alpha: 0.12),
            highlightColor: accent.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 24,
                    child: Center(
                      child: FaIcon(link.icon, size: 21, color: accent),
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      link.label,
                      maxLines: 1,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
