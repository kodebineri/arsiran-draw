import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';

import '../core/units.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';

Color get _transformAccent => ArsiranPalette.adapt(Color(0xFF4F7DF3));
Color get _transformAccentSoft => ArsiranPalette.adapt(Color(0xFF7DA2FF));
Color get _transformMuted => ArsiranPalette.adapt(Color(0xFF94A3B8));
Color get _transformSlate300 => ArsiranPalette.adapt(Color(0xFFCBD5E1));
class PreciseTransformPanel extends StatelessWidget {
  const PreciseTransformPanel({super.key, required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final bounds = c.selectedBounds;
    if (bounds == null) return SizedBox.shrink();
    final selectionKey = c.selectedObjectIds.join(',');
    final x = c.selectedAnchorX;
    final y = c.selectedAnchorY;
    final single = c.selectedObject;
    final image = single is ImageObject ? single : null;
    final ratioLocked =
        image != null ? image.aspectLocked : c.keepAspectRatio;
    void toggleRatioLock() {
      final next = !ratioLocked;
      if (image != null) {
        c.commitObjectChange(image.copyWith(aspectLocked: next));
      } else {
        c.setKeepAspectRatio(next);
      }
    }

    final artboard = c.doc.artboard;
    final lengthUnit = artboard.unit;
    final rotationUnit = artboard.rotationUnit;
    final dpi = artboard.dpi;

    String formatValue(double raw, {int decimals = 2}) {
      if (!raw.isFinite) return '0';
      var text = raw.toStringAsFixed(decimals);
      while (text.contains('.') &&
          (text.endsWith('0') || text.endsWith('.'))) {
        text = text.substring(0, text.length - 1);
      }
      return text;
    }

    String formatLength(double pixels) =>
        formatValue(unitFromPx(pixels, lengthUnit, dpi: dpi));

    String formatAngle(double degrees) => formatValue(
          angleFromDegrees(degrees, rotationUnit),
          decimals: rotationUnit == RotationUnit.rad ? 4 : 2,
        );

    Widget field({
      required String label,
      required String valueKeySuffix,
      required String value,
      required ValueChanged<double> onChanged,
      String suffix = '',
    }) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: _transformMuted,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
            SizedBox(height: 4),
            TextFormField(
              key: ValueKey(
                'transform-$valueKeySuffix-$selectionKey-$value-$suffix',
              ),
              initialValue: value,
              keyboardType: TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              textInputAction: TextInputAction.done,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: _transformSlate300,
                fontFamily: 'JetBrains Mono',
              ),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: ArsiranPalette.adapt(Color(0x14FFFFFF)),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                suffixText: suffix.isEmpty ? null : suffix,
                suffixStyle: TextStyle(
                  fontSize: 10.5,
                  color: _transformMuted,
                  fontFamily: 'JetBrains Mono',
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: _transformAccent),
                ),
              ),
              onFieldSubmitted: (text) {
                final parsed = double.tryParse(text.trim());
                if (parsed == null) {
                  c.showToast('Enter a valid number');
                  return;
                }
                onChanged(parsed);
              },
            ),
          ],
        ),
      );
    }

    Widget anchorCell(TransformAnchor anchor) {
      final active = c.transformAnchor == anchor;
      final ax = anchorFractionX(anchor);
      final ay = anchorFractionY(anchor);
      return Expanded(
        child: Tooltip(
          message: anchor.name.replaceAllMapped(
            RegExp(r'([A-Z])'),
            (m) => ' ${m.group(1)!.toLowerCase()}',
          ),
          child: InkWell(
            key: ValueKey('transform-anchor-${anchor.name}'),
            borderRadius: BorderRadius.circular(7),
            onTap: () => c.setTransformAnchor(anchor),
            child: Container(
              height: 32,
              decoration: BoxDecoration(
                color: active
                    ? ArsiranPalette.adapt(Color(0x334F7DF3))
                    : ArsiranPalette.adapt(Color(0x0DFFFFFF)),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: active
                      ? _transformAccentSoft
                      : ArsiranPalette.adapt(Color(0x1AFFFFFF)),
                ),
              ),
              child: Center(
                child: Container(
                  width: 18,
                  height: 14,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(
                      color: active
                          ? _transformAccentSoft
                          : ArsiranPalette.adapt(Color(0x66FFFFFF)),
                    ),
                  ),
                  child: Align(
                    alignment: Alignment(ax * 2 - 1, ay * 2 - 1),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: active ? _transformAccentSoft : ArsiranPalette.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      key: ValueKey('precise-transform-panel'),
      padding: EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(Color(0x33000000)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Precise Transform',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _transformSlate300,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              Text(
                'Anchor: ${c.transformAnchor.name}',
                style: TextStyle(
                  fontSize: 10,
                  color: _transformMuted,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Row(
            children: [
              field(
                valueKeySuffix: 'x',
                label: 'X',
                value: formatLength(x),
                suffix: lengthUnit.label,
                onChanged: (v) => c.setSelectedAnchorPosition(
                  x: pxFromUnit(v, lengthUnit, dpi: dpi),
                ),
              ),
              SizedBox(width: 8),
              field(
                valueKeySuffix: 'y',
                label: 'Y',
                value: formatLength(y),
                suffix: lengthUnit.label,
                onChanged: (v) => c.setSelectedAnchorPosition(
                  y: pxFromUnit(v, lengthUnit, dpi: dpi),
                ),
              ),
            ],
          ),
          SizedBox(height: 7),
          Row(
            children: [
              field(
                valueKeySuffix: 'width',
                label: 'Width',
                value: formatLength(bounds.width),
                suffix: lengthUnit.label,
                onChanged: (v) {
                  if (v <= 0) {
                    c.showToast('Width must be greater than 0');
                    return;
                  }
                  final widthPx = pxFromUnit(v, lengthUnit, dpi: dpi);
                  c.setSelectedSize(
                    width: widthPx,
                    height: ratioLocked && bounds.width > 0
                        ? widthPx * bounds.height / bounds.width
                        : null,
                  );
                },
              ),
              SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 16),
                  Tooltip(
                    message:
                        ratioLocked
                            ? 'Unlock aspect ratio'
                            : 'Lock aspect ratio',
                    child: InkWell(
                      key: const ValueKey('transform-ratio-lock'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: toggleRatioLock,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: ratioLocked
                              ? ArsiranPalette.adapt(Color(0x334F7DF3))
                              : ArsiranPalette.adapt(Color(0x0DFFFFFF)),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: ratioLocked
                                ? _transformAccentSoft
                                : ArsiranPalette.adapt(Color(0x1AFFFFFF)),
                          ),
                        ),
                        child: Icon(
                          ratioLocked
                              ? LucideIcons.lock
                              : LucideIcons.lockOpen,
                          size: 14,
                          color: ratioLocked
                              ? _transformAccentSoft
                              : _transformMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(width: 8),
              field(
                valueKeySuffix: 'height',
                label: 'Height',
                value: formatLength(bounds.height),
                suffix: lengthUnit.label,
                onChanged: (v) {
                  if (v <= 0) {
                    c.showToast('Height must be greater than 0');
                    return;
                  }
                  final heightPx = pxFromUnit(v, lengthUnit, dpi: dpi);
                  c.setSelectedSize(
                    width: ratioLocked && bounds.height > 0
                        ? heightPx * bounds.width / bounds.height
                        : null,
                    height: heightPx,
                  );
                },
              ),
            ],
          ),
          SizedBox(height: 7),
          Row(
            children: [
              field(
                valueKeySuffix: 'rotation',
                label: 'Rotation',
                value: formatAngle(c.selectedRotation),
                suffix: rotationUnit.suffix,
                onChanged: (v) =>
                    c.setSelectedRotation(degreesFromAngle(v, rotationUnit)),
              ),
              SizedBox(width: 8),
              field(
                valueKeySuffix: 'shear',
                label: 'Shear',
                value: formatAngle(c.selectedShear),
                suffix: rotationUnit.suffix,
                onChanged: (v) =>
                    c.setSelectedShear(degreesFromAngle(v, rotationUnit)),
              ),
            ],
          ),
          SizedBox(height: 9),
          Text(
            'Anchor Point',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: _transformMuted,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          SizedBox(height: 5),
          Column(
            children: [
              for (final row in [
                [
                  TransformAnchor.topLeft,
                  TransformAnchor.topCenter,
                  TransformAnchor.topRight,
                ],
                [
                  TransformAnchor.centerLeft,
                  TransformAnchor.center,
                  TransformAnchor.centerRight,
                ],
                [
                  TransformAnchor.bottomLeft,
                  TransformAnchor.bottomCenter,
                  TransformAnchor.bottomRight,
                ],
              ]) ...[
                Row(
                  children: [
                    anchorCell(row[0]),
                    SizedBox(width: 5),
                    anchorCell(row[1]),
                    SizedBox(width: 5),
                    anchorCell(row[2]),
                  ],
                ),
                if (row != [
                  TransformAnchor.bottomLeft,
                  TransformAnchor.bottomCenter,
                  TransformAnchor.bottomRight,
                ])
                  SizedBox(height: 5),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
