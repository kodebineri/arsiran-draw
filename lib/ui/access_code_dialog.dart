import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../state/studio_controller.dart';
import 'app_palette.dart';
import 'phone_sheet.dart';

/// Hidden reviewer/local access-code unlock dialog, opened after tapping the
/// version info in About four times.
Future<bool?> showAccessCodeDialog(
  BuildContext context, {
  required StudioController controller,
}) {
  return showPhoneAwareDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_, sheet) =>
        _AccessCodeDialog(controller: controller, sheet: sheet),
  );
}

class _AccessCodeDialog extends StatefulWidget {
  const _AccessCodeDialog({
    required this.controller,
    this.sheet = false,
  });

  final StudioController controller;
  final bool sheet;

  @override
  State<_AccessCodeDialog> createState() => _AccessCodeDialogState();
}

class _AccessCodeDialogState extends State<_AccessCodeDialog> {
  final TextEditingController _codeController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Enter an access code.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.controller.redeemAccessCode(code);
    if (!mounted) return;
    if (result.isValid) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = result.displayMessage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = ArsiranPalette.primaryText;
    final muted = ArsiranPalette.mutedText;
    final border = ArsiranPalette.border;
    final danger = ArsiranPalette.adapt(const Color(0xFFFDA4AF));
    final dialog = AlertDialog(
      key: const ValueKey('access-code-dialog'),
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
      title: Row(
        children: [
          Icon(LucideIcons.keyRound, size: 18, color: ArsiranPalette.accentSoft),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Enter Access Code',
              style: TextStyle(
                color: text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Enter an active access code to unlock Arsiran Draw Pro on this device.',
              style: TextStyle(
                color: muted,
                fontSize: 11.5,
                height: 1.4,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('access-code-field'),
              controller: _codeController,
              autofocus: true,
              enabled: !_busy,
              onSubmitted: (_) => _submit(),
              style: TextStyle(color: text, fontSize: 12.5),
              decoration: InputDecoration(
                hintText: 'Access code',
                hintStyle: TextStyle(color: muted, fontSize: 12.5),
                filled: true,
                fillColor: ArsiranPalette.adapt(const Color(0x4D000000)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: ArsiranPalette.accent),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                key: const ValueKey('access-code-error'),
                style: TextStyle(
                  color: danger,
                  fontSize: 11.5,
                  height: 1.35,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('access-code-cancel'),
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(
            foregroundColor: muted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('access-code-submit'),
          onPressed: _busy ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: ArsiranPalette.accent,
            foregroundColor: ArsiranPalette.onAccent,
            disabledBackgroundColor: ArsiranPalette.adapt(const Color(0x334F7DF3)),
            disabledForegroundColor: muted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: _busy
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: ArsiranPalette.onAccent,
                  ),
                )
              : const Text('Unlock'),
        ),
      ],
    );
    return presentPhoneDialog(sheet: widget.sheet, dialog: dialog);
  }
}
