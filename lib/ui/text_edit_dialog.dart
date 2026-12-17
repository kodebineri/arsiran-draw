import 'package:material_ui/material_ui.dart';

import '../core/text_layout.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';

Future<void> editTextObjectDialog(
  BuildContext context,
  StudioController controller,
  TextObject obj,
) async {
  controller.startEditingText(obj.id);
  final result = await showDialog<String>(
    context: context,
    builder: (_) => _TextEditDialog(initialContent: obj.content),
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

class _TextEditDialog extends StatefulWidget {
  const _TextEditDialog({required this.initialContent});

  final String initialContent;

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
    return AlertDialog(
      backgroundColor: const Color(0xFF191C23),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0x1FFFFFFF)),
      ),
      title: const Text(
        'Edit Text',
        style: TextStyle(
          color: Colors.white,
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
          style: const TextStyle(
            color: Colors.white,
            fontFamily: 'Plus Jakarta Sans',
          ),
          decoration: InputDecoration(
            hintText: 'Type your text…',
            hintStyle: const TextStyle(color: Color(0xFF64748B)),
            filled: true,
            fillColor: const Color(0x4D000000),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0x26FFFFFF)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF4F7DF3)),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF94A3B8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF4F7DF3),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
