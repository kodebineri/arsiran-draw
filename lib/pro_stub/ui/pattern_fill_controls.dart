import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/studio_controller.dart';
import '../../ui/app_palette.dart';

/// Free-build fallback for pattern fill controls. Pro pattern fills are not
/// bundled in the free build, so the picker shows a short notice instead.
class PatternFillControls extends StatelessWidget {
  const PatternFillControls({
    super.key,
    required this.controller,
    this.compact = false,
    this.showSliders = true,
  });

  final StudioController controller;
  final bool compact;
  final bool showSliders;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 6 : 8,
      ),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(const Color(0x0DFFFFFF)),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: ArsiranPalette.adapt(const Color(0x14FFFFFF)),
        ),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.crown, size: 12, color: ArsiranPalette.pro),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              'Pattern fills are part of Arsiran Draw Pro.',
              style: TextStyle(
                fontSize: compact ? 10.5 : 11,
                color: ArsiranPalette.mutedText,
                fontFamily: 'Plus Jakarta Sans',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
