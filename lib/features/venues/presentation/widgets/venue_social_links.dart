// lib/features/venues/presentation/widgets/venue_social_links.dart
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/services/haptics_service.dart';

/// One way to reach the venue: its brand mark, a label, and where it goes.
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
        icon: FontAwesomeIcons.facebook,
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

/// The venue's socials as one quiet card of link rows — each network's own
/// mark in the app's green accent, its name, and an
/// outward arrow that leans toward the exit on press. Rows rise in one
/// after another the first time the card is built; with reduced motion
/// they're simply there.
class VenueSocialLinks extends StatefulWidget {
  final List<VenueSocialLink> links;

  const VenueSocialLinks({super.key, required this.links});

  @override
  State<VenueSocialLinks> createState() => _VenueSocialLinksState();
}

class _VenueSocialLinksState extends State<VenueSocialLinks>
    with SingleTickerProviderStateMixin {
  static const _rowDuration = 420;
  static const _stagger = 60;

  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds:
          _rowDuration + _stagger * (widget.links.length - 1).clamp(0, 8),
    ),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Animation<double> _rowAnimation(int index) {
    final total = _entrance.duration!.inMilliseconds;
    final start = (index * _stagger) / total;
    final end = ((index * _stagger) + _rowDuration) / total;
    return CurvedAnimation(
      parent: _entrance,
      curve: Interval(
        start.clamp(0.0, 1.0),
        end.clamp(0.0, 1.0),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final links = widget.links;
    if (links.isEmpty) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              for (var i = 0; i < links.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 60,
                    color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                _Reveal(
                  animation: _rowAnimation(i),
                  child: _SocialRow(link: links[i]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Fade + short rise driven by [animation]; at 1 it's a plain child.
class _Reveal extends AnimatedWidget {
  final Widget child;

  const _Reveal({required Animation<double> animation, required this.child})
    : super(listenable: animation);

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    if (t >= 1) return child;
    return Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, (1 - t) * 10), child: child),
    );
  }
}

class _SocialRow extends StatefulWidget {
  final VenueSocialLink link;

  const _SocialRow({required this.link});

  @override
  State<_SocialRow> createState() => _SocialRowState();
}

class _SocialRowState extends State<_SocialRow> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final link = widget.link;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      link: true,
      label: link.label,
      excludeSemantics: true,
      child: InkWell(
        // Haptic on touch-down, so the feel lands with the press rather
        // than after the finger lifts.
        onTapDown: (_) => HapticsService.tap(),
        onHighlightChanged: (v) => setState(() => _pressed = v),
        onTap: () => launchUrl(link.uri, mode: LaunchMode.externalApplication),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                _BrandMark(link: link),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        link.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedSlide(
                  offset: _pressed && !reduceMotion
                      ? const Offset(0.18, -0.18)
                      : Offset.zero,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  child: TweenAnimationBuilder<Color?>(
                    tween: ColorTween(
                      end: _pressed
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                    ),
                    duration: const Duration(milliseconds: 160),
                    builder: (context, color, _) =>
                        Icon(Icons.north_east_rounded, size: 18, color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The network's mark on its own, in the app's green accent — no tile,
/// tint or glow behind it. Sits in a fixed-width slot so every label
/// starts on the same line whatever the glyph's own width.
class _BrandMark extends StatelessWidget {
  final VenueSocialLink link;

  const _BrandMark({required this.link});

  static const double slot = 28;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: slot,
      child: Center(
        child: FaIcon(
          link.icon,
          size: 22,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
