import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'fox_mascot.dart';

/// Transient toast shown above the app shell. Celebration toasts add the
/// celebrating fox mascot and a soft Pro-gold border for milestone moments
/// such as unlocking Pro, the first export, or a completed batch export.
class AppToastBanner extends StatelessWidget {
  const AppToastBanner({
    super.key,
    required this.message,
    this.celebrate = false,
  });

  final String message;
  final bool celebrate;

  @override
  Widget build(BuildContext context) {
    final borderColor = celebrate
        ? ArsiranPalette.pro.withValues(alpha: 0.65)
        : const Color(0x33FFFFFF);
    return Container(
      key: const ValueKey('app-toast-banner'),
      constraints: const BoxConstraints(maxWidth: 460),
      padding: EdgeInsets.fromLTRB(
        celebrate ? 12 : 16,
        celebrate ? 8 : 10,
        celebrate ? 16 : 16,
        celebrate ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: const Color(0xEE0D0F14),
        borderRadius: BorderRadius.circular(celebrate ? 16 : 12),
        border: Border.all(color: borderColor),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (celebrate) ...[
            const FoxMascot(
              asset: foxMascotCelebrateAsset,
              imageKey: ValueKey('toast-mascot'),
              size: 36,
              semanticLabel: 'Arsiran Draw fox mascot celebrating',
            ),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFFF8FAFC),
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
