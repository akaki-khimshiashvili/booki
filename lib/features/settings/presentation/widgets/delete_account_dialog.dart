// lib/features/settings/presentation/widgets/delete_account_dialog.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../l10n/generated/app_localizations.dart';

Future<void> showDeleteAccountDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => const _DeleteAccountDialog(),
  );
}

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _controller = TextEditingController();
  bool _isValid = false;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final phrase = AppLocalizations.of(context)!.deleteAccountConfirmPhrase;
      final matches = _controller.text.trim().toLowerCase() == phrase;
      if (matches != _isValid) {
        setState(() => _isValid = matches);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleDelete() async {
    setState(() => _isDeleting = true);

    final controller = ref.read(accountDeletionProvider.notifier);
    final success = await controller.deleteAccount();

    if (!mounted) return;

    if (success) {
      // Close the dialog first
      Navigator.of(context).pop();
      // Then clear the entire navigation stack back to root,
      // so no stale authenticated screens remain reachable
      Navigator.of(
        context,
        rootNavigator: true,
      ).popUntil((route) => route.isFirst);
    } else {
      setState(() => _isDeleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.genericErrorTryAgain),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final phrase = l10n.deleteAccountConfirmPhrase;
    // The phrase is bolded wherever the sentence puts it, since
    // English and Georgian place it differently.
    final prompt = l10n.deleteAccountTypeToConfirm(phrase);
    final at = prompt.indexOf(phrase);
    return AlertDialog(
      title: Text(l10n.deleteAccount),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.deleteAccountWarning),
          const SizedBox(height: 16),
          Text.rich(
            TextSpan(
              text: at < 0 ? prompt : prompt.substring(0, at),
              children: [
                if (at >= 0) ...[
                  TextSpan(
                    text: phrase,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  TextSpan(text: prompt.substring(at + phrase.length)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            enabled: !_isDeleting,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isDeleting ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: (_isValid && !_isDeleting) ? _handleDelete : null,
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: _isDeleting
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.deleteAccount),
        ),
      ],
    );
  }
}
