// lib/core/widgets/load_error_view.dart
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import 'liquid_glass.dart';

/// True when [error] is the device having no connection (DNS lookup
/// failed, network unreachable, timed out) rather than the server
/// answering with a problem. Supabase/http wrap these in their own
/// exception types, so the message text is checked as well.
bool isOfflineError(Object error) {
  if (error is SocketException || error is TimeoutException) return true;
  final text = error.toString();
  return const [
    'SocketException',
    'Failed host lookup',
    'ClientException',
    'Network is unreachable',
    'Connection refused',
    'Connection closed',
    'Connection reset',
  ].any(text.contains);
}

/// What a screen shows instead of its content when loading fails — a
/// plain-language explanation, never the raw exception text. Being offline
/// gets its own message (and the reminder that saved places still work);
/// anything else gets a generic one. [onRetry] adds a "Try again" button.
class LoadErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback? onRetry;

  const LoadErrorView({super.key, required this.error, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final offline = isOfflineError(error);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
              size: 44,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 14),
            Text(
              offline ? l10n.loadErrorOfflineTitle : l10n.loadErrorTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              offline ? l10n.loadErrorOfflineBody : l10n.loadErrorBody,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: 200,
                child: GlassButton(
                  onPressed: onRetry,
                  height: 46,
                  child: Text(l10n.loadErrorRetry),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
