import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';
import 'phone_sheet.dart';

import '../core/text_layout.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';

Future<void> editTextObjectDialog(
  BuildContext context,
  StudioController controller,
  TextObject obj,
) async {
  controller.startEditingText(obj.id);
  final result = await showPhoneAwareDialog<String>(
    context: context,
    builder: (_, sheet) =>
        _TextEditDialog(initialContent: obj.content, sheet: sheet),
  );
  controller.finishEditingText();
  if (result != null && result != obj.content) {
    final current =
        controller.doc.objects.where((o) => o.id == obj.id).firstOrNull;
    if (current is TextObject) {
      controller.commitObjectChange(
        syncTextObjectDimensions(current.copyWith(content: result)),
      );
    }
  }
}

Future<void> editButtonLabelDialog(
  BuildContext context,
  StudioController controller,
  ButtonObject obj,
) async {
  final result = await showPhoneAwareDialog<String>(
    context: context,
    builder: (_, sheet) => _TextEditDialog(
      initialContent: obj.content,
      title: 'Edit Button Label',
      hint: 'Button label',
      sheet: sheet,
    ),
  );
  if (result != null && result != obj.content) {
    final current =
        controller.doc.objects.where((o) => o.id == obj.id).firstOrNull;
    if (current is ButtonObject) {
      controller.commitObjectChange(current.copyWith(content: result));
    }
  }
}

class _TextEditDialog extends StatefulWidget {
  const _TextEditDialog({
    required this.initialContent,
    this.title = 'Edit Text',
    this.hint = 'Type your text.',
    this.sheet = false,
  });

  final String initialContent;
  final String title;
  final String hint;
  final bool sheet;

  @override
  State<_TextEditDialog> createState() => _TextEditDialogState();
}

class _TextEditDialogState extends State<_TextEditDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialContent);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
          fontSize: 17,
          fontWeight: FontWeight.w600,
          fontFamily: 'Plus Jakarta Sans',
        ),
      ),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: _controller,
          autofocus: true,
          maxLines: null,
          minLines: 3,
          style: TextStyle(
            color: ArsiranPalette.white,
            fontFamily: 'Plus Jakarta Sans',
          ),
          decoration: InputDecoration(
            hintText: widget.hint,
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
          onPressed: () => Navigator.of(context).pop(_controller.text),
          style: FilledButton.styleFrom(
            backgroundColor: ArsiranPalette.adapt(Color(0xFF4F7DF3)),
            foregroundColor: ArsiranPalette.onAccent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text('Apply'),
        ),
      ],
    );
    return presentPhoneDialog(sheet: widget.sheet, dialog: dialog);
  }
}
