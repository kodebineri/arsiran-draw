import 'package:material_ui/material_ui.dart';

import '../core/units.dart';
import '../models/vector.dart';

Future<void> showArtboardSizeLimitDialog(
  BuildContext context, {
  LengthUnit unit = LengthUnit.px,
  double dpi = defaultDpi,
  String? detail,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: const Color(0xFF191C23),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0x1FFFFFFF)),
      ),
      title: const Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 20,
            color: Color(0xFFFCD34D),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Canvas Size Limit',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (detail != null) ...[
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFFE2E8F0),
                  height: 1.4,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              const SizedBox(height: 10),
            ],
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0x1AF59E0B),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0x33F59E0B)),
              ),
              child: Text(
                artboardSizeLimitSummary(unit: unit, dpi: dpi),
                key: const ValueKey('artboard-size-limit-details'),
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFFDE68A),
                  height: 1.4,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const ValueKey('artboard-size-limit-ok'),
          onPressed: () => Navigator.of(context).pop(),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF4F7DF3),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
