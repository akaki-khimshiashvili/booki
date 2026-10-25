// lib/features/venues/presentation/widgets/venue_social_links.dart
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';

/// One way to reach the venue: its brand logo, a label (for screen
/// readers and the long-press tooltip), and where it goes.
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
/// hasn't set -- or that isn't a real link to that network. The values are
/// typed in by the venue, so each must be an http(s) URL on the network's
/// own domain (any http(s) site for the website); anything else -- another
/// app's deep link, `intent:`, `sms:`, a malformed URL -- is left out
/// instead of being handed to the OS. Empty when there's nothing to show.
List<VenueSocialLink> venueSocialLinks({
  String? whatsapp,
  String? instagramUrl,
  String? facebookUrl,
  String? telegramUrl,
  String? websiteUrl,
  required String websiteLabel,
}) {
  final whatsappDigits = whatsapp?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
  final instagram = _webLink(instagramUrl, const [
    'instagram.com',
    'instagr.am',
  ]);
  final facebook = _webLink(facebookUrl, const [
    'facebook.com',
    'fb.com',
    'fb.me',
  ]);
  final telegram = _webLink(telegramUrl, const ['t.me', 'telegram.me']);
  final website = _webLink(websiteUrl, null);
  return [
    if (whatsappDigits.isNotEmpty)
      VenueSocialLink(
        icon: FontAwesomeIcons.whatsapp,
        label: 'WhatsApp',
        uri: Uri.https('wa.me', '/$whatsappDigits'),
      ),
    if (instagram != null)
      VenueSocialLink(
        icon: FontAwesomeIcons.instagram,
        label: 'Instagram',
        uri: instagram,
      ),
    if (facebook != null)
      VenueSocialLink(
        icon: FontAwesomeIcons.squareFacebook,
        label: 'Facebook',
        uri: facebook,
      ),
    if (telegram != null)
      VenueSocialLink(
        icon: FontAwesomeIcons.telegram,
        label: 'Telegram',
        uri: telegram,
      ),
    if (website != null)
      VenueSocialLink(
        icon: FontAwesomeIcons.globe,
        label: websiteLabel,
        uri: website,
      ),
  ];
}

/// [raw] as an http(s) URL, or null. With [domains], the host must be one
/// of them or a subdomain (www., m., ...).
Uri? _webLink(String? raw, List<String>? domains) {
  final uri = raw == null ? null : Uri.tryParse(raw.trim());
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
    return null;
  }
  final host = uri.host.toLowerCase();
  if (host.isEmpty) return null;
  if (domains != null &&
      !domains.any((d) => host == d || host.endsWith('.$d'))) {
    return null;
  }
  return uri;
}

/// The venue's socials as a row of rounded-square glass buttons — no
/// panel or labels around them, just each brand's logo drawn in the app's
/// own accent so the row belongs to Booki rather than five brand colors.
class VenueSocialLinks extends StatelessWidget {
  final List<VenueSocialLink> links;

  const VenueSocialLinks({super.key, required this.links});

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [for (final link in links) _SocialButton(link: link)],
    );
  }
}

class _SocialButton extends StatelessWidget {
  final VenueSocialLink link;

  const _SocialButton({required this.link});

  static const double _size = 52;
  static const _radius = BorderRadius.all(Radius.circular(16));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Tooltip(
      message: link.label,
      child: Semantics(
        button: true,
        label: link.label,
        child: PressFeedback(
          scale: 0.92,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Haptic on touch-down, so the feel lands with the press dip
            // rather than after the finger lifts (apple-design §1, §13).
            onTapDown: (_) => HapticsService.tap(),
            onTap: () =>
                launchUrl(link.uri, mode: LaunchMode.externalApplication),
            child: ClipRRect(
              borderRadius: _radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  width: _size,
                  height: _size,
                  decoration: BoxDecoration(
                    borderRadius: _radius,
                    // Frosted fill: translucent, lighter at the top-left
                    // catch-light, with a faint wash of the app's accent.
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.alphaBlend(
                          colorScheme.primary.withValues(
                            alpha: isDark ? 0.10 : 0.06,
                          ),
                          Colors.white.withValues(alpha: isDark ? 0.14 : 0.7),
                        ),
                        Color.alphaBlend(
                          colorScheme.primary.withValues(
                            alpha: isDark ? 0.16 : 0.10,
                          ),
                          Colors.white.withValues(alpha: isDark ? 0.04 : 0.3),
                        ),
                      ],
                    ),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.16)
                          : colorScheme.outline.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Specular sheen across the top half of the tile.
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: _radius,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.white.withValues(
                                  alpha: isDark ? 0.12 : 0.5,
                                ),
                                Colors.white.withValues(alpha: 0),
                              ],
                              stops: const [0.0, 0.5],
                            ),
                          ),
                        ),
                      ),
                      FaIcon(link.icon, size: 22, color: colorScheme.primary),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
