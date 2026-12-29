import 'package:material_ui/material_ui.dart';

import '../core/pro_license.dart';

/// Free-build fallback Pro asset license dialog.
Future<void> showProAssetLicenseDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const ValueKey('pro-asset-license-dialog'),
      title: const Text('Pro Asset License'),
      content: Text(
        '$proAssetLicenseSummary\n\n'
        'Pro templates, vector packs, pattern fills, and curated palettes are '
        'available with Arsiran Draw Pro.',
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
