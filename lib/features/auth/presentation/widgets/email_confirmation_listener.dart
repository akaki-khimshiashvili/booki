// lib/features/auth/presentation/widgets/email_confirmation_listener.dart
import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../../data/auth_repository.dart';

/// Tells the diner how the sign-up confirmation link went when it opens
/// the app (booki://login-callback, forwarded by the email-confirmed web
/// page — see hosting/index.html).
///
/// supabase_flutter handles the link itself and signs the diner in; this
/// only waits on that to pick the message. The sign-in only lands on the
/// device that started sign-up (PKCE keeps the code verifier there), so
/// on any other device the email is confirmed but there's no session —
/// that case gets "log in to continue" instead of a welcome.
class EmailConfirmationListener extends StatefulWidget {
  const EmailConfirmationListener({super.key, required this.child});

  final Widget child;

  @override
  State<EmailConfirmationListener> createState() =>
      _EmailConfirmationListenerState();
}

class _EmailConfirmationListenerState extends State<EmailConfirmationListener> {
  StreamSubscription<Uri>? _links;

  @override
  void initState() {
    super.initState();
    // Also emits the link the app was cold-started with.
    _links = AppLinks().uriLinkStream.listen(_handle, onError: (_) {});
  }

  @override
  void dispose() {
    _links?.cancel();
    super.dispose();
  }

  Future<void> _handle(Uri uri) async {
    final callback = Uri.parse(AuthRepository.appCallbackUrl);
    if (uri.scheme != callback.scheme || uri.host != callback.host) return;

    // Supabase reports a dead link in the query (PKCE) or the fragment.
    final params = {
      ...Uri.splitQueryString(uri.fragment),
      ...uri.queryParameters,
    };
    final failed =
        params.containsKey('error') || params.containsKey('error_code');
    if (!failed && !params.containsKey('code')) return;

    final signedIn = !failed && await _waitForSession();
    if (!mounted) return;

    final l10n = AppLocalizations.of(context)!;
    final message = failed
        ? l10n.emailLinkExpired
        : signedIn
        ? l10n.emailConfirmedWelcome
        : l10n.emailConfirmedLogIn;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: failed ? Colors.red : null,
          duration: const Duration(seconds: 5),
        ),
      );
  }

  Future<bool> _waitForSession() async {
    final auth = Supabase.instance.client.auth;
    if (auth.currentSession != null) return true;
    try {
      await auth.onAuthStateChange
          .firstWhere((state) => state.session != null)
          .timeout(const Duration(seconds: 10));
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
