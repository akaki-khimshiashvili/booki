// lib/core/widgets/editable_text_tile.dart
import 'package:flutter/material.dart';
import '../../l10n/generated/app_localizations.dart';

class EditableTextTile extends StatefulWidget {
  final String label;
  final String? value;

  /// Shown while there's no value; "Not set" in the diner's language
  /// when left out.
  final String? placeholder;
  final Future<bool> Function(String newValue) onSave;
  final int? maxLength;

  /// Checked before saving; a non-null result is shown instead of saving.
  final String? Function(String value)? validator;

  /// Read after a failed save for a specific reason ("already taken")
  /// instead of the generic "Failed to update".
  final String? Function()? failureMessage;
  final TextInputType? keyboardType;

  /// Shown before the value while editing and viewing (e.g. "@").
  final String? prefixText;

  const EditableTextTile({
    super.key,
    required this.label,
    required this.value,
    required this.onSave,
    this.placeholder,
    this.maxLength,
    this.validator,
    this.failureMessage,
    this.keyboardType,
    this.prefixText,
  });

  @override
  State<EditableTextTile> createState() => _EditableTextTileState();
}

class _EditableTextTileState extends State<EditableTextTile> {
  bool _isEditing = false;
  bool _saving = false;
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value ?? '');
  }

  @override
  void didUpdateWidget(covariant EditableTextTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing && oldWidget.value != widget.value) {
      _controller.text = widget.value ?? '';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _startEdit() {
    _controller.text = widget.value ?? '';
    setState(() => _isEditing = true);
  }

  void _cancel() {
    _controller.text = widget.value ?? '';
    setState(() => _isEditing = false);
  }

  Future<void> _save() async {
    final trimmed = _controller.text.trim();

    if (widget.maxLength != null && trimmed.length > widget.maxLength!) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            )!.fieldTooLong(widget.label, widget.maxLength!),
          ),
        ),
      );
      return;
    }

    final invalid = widget.validator?.call(trimmed);
    if (invalid != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(invalid)));
      return;
    }

    setState(() => _saving = true);
    final success = await widget.onSave(trimmed);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (success) _isEditing = false;
    });
    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.failureMessage?.call() ??
                AppLocalizations.of(context)!.fieldUpdateFailed(widget.label),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          if (!_isEditing)
            Row(
              children: [
                Expanded(
                  child: Text(
                    (widget.value == null || widget.value!.isEmpty)
                        ? widget.placeholder ??
                              AppLocalizations.of(context)!.fieldNotSet
                        : '${widget.prefixText ?? ''}${widget.value!}',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: (widget.value == null || widget.value!.isEmpty)
                          ? Theme.of(context).colorScheme.onSurfaceVariant
                          : null,
                      fontStyle: (widget.value == null || widget.value!.isEmpty)
                          ? FontStyle.italic
                          : FontStyle.normal,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: _startEdit,
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        autofocus: true,
                        maxLength: widget.maxLength,
                        keyboardType: widget.keyboardType,
                        decoration: InputDecoration(
                          isDense: true,
                          border: const OutlineInputBorder(),
                          prefixText: widget.prefixText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: _saving
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check, color: Colors.green),
                      onPressed: _saving ? null : _save,
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.red),
                      onPressed: _saving ? null : _cancel,
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}
