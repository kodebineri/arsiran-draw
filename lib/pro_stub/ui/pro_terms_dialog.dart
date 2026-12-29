import 'package:material_ui/material_ui.dart';

/// Free-build fallback Pro terms dialog.
Future<void> showProTermsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const ValueKey('pro-terms-dialog'),
      title: const Text('Pro Terms of Service'),
      content: const Text(
        'Arsiran Draw Pro is a one-time purchase that unlocks Pro brushes, '
        'patterns, templates, vector packs, and production export tools. '
        'Purchases are handled by Google Play or the App Store.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
