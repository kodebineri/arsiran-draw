import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';
import 'phone_sheet.dart';

import '../core/units.dart';
import '../models/vector.dart';

Future<void> showArtboardSizeLimitDialog(
  BuildContext context, {
  LengthUnit unit = LengthUnit.px,
  double dpi = defaultDpi,
  String? detail,
}) {
  return showPhoneAdaptiveDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
      ),
      title: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 20,
            color: ArsiranPalette.adapt(Color(0xFFFCD34D)),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Canvas Size Limit',
              style: TextStyle(
                color: ArsiranPalette.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (detail != null) ...[
              Text(
                detail,
                style: TextStyle(
                  fontSize: 12.5,
                  color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                  height: 1.4,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 10),
            ],
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ArsiranPalette.adapt(Color(0x1AF59E0B)),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ArsiranPalette.adapt(Color(0x33F59E0B))),
              ),
              child: Text(
                artboardSizeLimitSummary(unit: unit, dpi: dpi),
                key: ValueKey('artboard-size-limit-details'),
                style: TextStyle(
                  fontSize: 12,
                  color: ArsiranPalette.adapt(Color(0xFFFDE68A)),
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
          key: ValueKey('artboard-size-limit-ok'),
          onPressed: () => Navigator.of(context).pop(),
          style: FilledButton.styleFrom(
            backgroundColor: ArsiranPalette.adapt(Color(0xFF4F7DF3)),
            foregroundColor: ArsiranPalette.onAccent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text('OK'),
        ),
      ],
    ),
  );
}
