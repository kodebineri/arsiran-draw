import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';
import 'phone_sheet.dart';

Future<String?> showRenameDialog(
  BuildContext context, {
  required String title,
  required String initialValue,
  String confirmLabel = 'Rename',
}) {
  return showPhoneAwareDialog<String>(
    context: context,
    builder: (_, sheet) => _RenameDialog(
      title: title,
      initialValue: initialValue,
      confirmLabel: confirmLabel,
      sheet: sheet,
    ),
  );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({
    required this.title,
    required this.initialValue,
    required this.confirmLabel,
    this.sheet = false,
  });

  final String title;
  final String initialValue;
  final String confirmLabel;
  final bool sheet;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initialValue.length,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final next = _controller.text.trim();
    Navigator.of(context).pop(next.isEmpty ? null : next);
  }

  @override
  Widget build(BuildContext context) {
    final dialog = AlertDialog(
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
      ),
      title: Text(
        widget.title,
        style: TextStyle(
          color: ArsiranPalette.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFamily: 'Plus Jakarta Sans',
        ),
      ),
      content: SizedBox(
        width: 380,
        child: TextField(
          key: ValueKey('rename-dialog-field'),
          controller: _controller,
          autofocus: true,
          onSubmitted: (_) => _submit(),
          style: TextStyle(
            color: ArsiranPalette.white,
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 14,
          ),
          decoration: InputDecoration(
            hintText: 'Enter name…',
            hintStyle: TextStyle(color: ArsiranPalette.adapt(Color(0xFF64748B))),
            filled: true,
            fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: ArsiranPalette.adapt(Color(0x26FFFFFF))),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: ArsiranPalette.adapt(Color(0xFF4F7DF3))),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: ArsiranPalette.adapt(Color(0xFF94A3B8)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: ArsiranPalette.adapt(Color(0xFF4F7DF3)),
            foregroundColor: ArsiranPalette.onAccent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
    return presentPhoneDialog(sheet: widget.sheet, dialog: dialog);
  }
}
