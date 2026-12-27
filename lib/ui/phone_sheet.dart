import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';

/// True when phone-first bottom-sheet modals should be used: narrow, portrait
/// screens. Tablets and desktops keep the centered dialogs.
bool isPhonePortrait(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width < 768 && size.height > size.width;
}

/// Opens a modal bottom sheet sized for the phone, keeping the sheet above the
/// on-screen keyboard (both dialogs contain text fields).
Future<T?> showPhoneSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double heightFactor = 0.9,
  double maxHeight = 720,
  bool fitContent = false,
  bool isDismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: ArsiranPalette.adapt(const Color(0x80000000)),
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (sheetContext) {
      final media = MediaQuery.sizeOf(sheetContext);
      final keyboard = MediaQuery.viewInsetsOf(sheetContext).bottom;
      final available = math.max(240.0, media.height - keyboard);
      final limit = math.min(maxHeight, available * heightFactor);
      final child = builder(sheetContext);
      final Widget sheet = fitContent
          ? SizedBox(
              width: double.infinity,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: limit),
                child: child,
              ),
            )
          : SizedBox(width: double.infinity, height: limit, child: child);
      return AnimatedPadding(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: keyboard),
        child: sheet,
      );
    },
  );
}

/// Shows a dialog on desktop/tablet, or on a phone bottom sheet when portrait.
/// The builder receives `sheet: true` when it must return the sheet body via
/// [presentPhoneDialog] wrapping its AlertDialog (so the AlertDialog fields —
/// title, content, actions — can be mapped into the sheet chrome).
Future<T?> showPhoneAwareDialog<T>({
  required BuildContext context,
  required Widget Function(BuildContext context, bool sheet) builder,
  bool barrierDismissible = true,
  double heightFactor = 0.88,
  double maxHeight = 720,
}) {
  if (!isPhonePortrait(context)) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (dialogContext) => builder(dialogContext, false),
    );
  }
  return showPhoneSheet<T>(
    context: context,
    fitContent: true,
    heightFactor: heightFactor,
    maxHeight: maxHeight,
    isDismissible: barrierDismissible,
    builder: (sheetContext) => builder(sheetContext, true),
  );
}

/// Wraps an [AlertDialog] into the phone bottom-sheet layout when [sheet] is
/// true, otherwise returns the original dialog widget unchanged.
Widget presentPhoneDialog({
  required bool sheet,
  required AlertDialog dialog,
}) {
  return sheet ? _PhoneAlertSheet(dialog: dialog) : dialog;
}

/// Shows an [AlertDialog]-building callback on desktop/tablet, or converts the
/// returned [AlertDialog] into a phone bottom sheet on portrait phones. Use
/// this only when [builder] directly returns an [AlertDialog]; stateful dialog
/// wrappers should use [showPhoneAwareDialog] + [presentPhoneDialog].
Future<T?> showPhoneAdaptiveDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showPhoneAwareDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (dialogContext, sheet) {
      final dialog = builder(dialogContext);
      if (dialog is! AlertDialog) return dialog;
      return presentPhoneDialog(sheet: sheet, dialog: dialog);
    },
  );
}

class _PhoneAlertSheet extends StatelessWidget {
  const _PhoneAlertSheet({required this.dialog});

  final AlertDialog dialog;

  @override
  Widget build(BuildContext context) {
    final actions = dialog.actions ?? const <Widget>[];
    Widget? footer;
    if (actions.length == 1) {
      footer = SizedBox(
        width: double.infinity,
        height: 44,
        child: actions.single,
      );
    } else if (actions.length == 2) {
      footer = Row(
        children: [
          Expanded(child: SizedBox(height: 44, child: actions[0])),
          const SizedBox(width: 10),
          Expanded(child: SizedBox(height: 44, child: actions[1])),
        ],
      );
    } else if (actions.isNotEmpty) {
      footer = Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final action in actions)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: action,
            ),
        ],
      );
    }
    return PhoneSheetScaffold(
      key: const ValueKey('adaptive-dialog-sheet'),
      titleWidget: dialog.title ?? const SizedBox.shrink(),
      closeKey: const ValueKey('adaptive-dialog-close'),
      onClose: () => Navigator.of(context).pop(),
      fitContent: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: dialog.content ?? const SizedBox.shrink(),
      ),
      footer: footer,
    );
  }
}

/// Shared phone modal chrome: drag handle, title row with close button,
/// scrollable body, and an optional sticky footer for the dialog actions.
class PhoneSheetScaffold extends StatelessWidget {
  const PhoneSheetScaffold({
    super.key,
    this.title,
    this.titleWidget,
    required this.onClose,
    required this.body,
    this.footer,
    this.closeKey,
    this.titleKey,
    this.fitContent = false,
  });

  final String? title;

  /// Custom header widget (e.g. an AlertDialog title) used when [title] is
  /// null. Rendered with the sheet title text style as the default.
  final Widget? titleWidget;
  final VoidCallback onClose;
  final Widget body;
  final Widget? footer;
  final Key? closeKey;
  final Key? titleKey;

  /// When true the sheet wraps its content's natural height (up to the sheet
  /// limit) instead of forcing a fixed height; callers should make [body]
  /// naturally sized (e.g. a scroll view or short column).
  final bool fitContent;

  @override
  Widget build(BuildContext context) {
    final topRadius = const BorderRadius.vertical(top: Radius.circular(20));
    return Material(
      color: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 16,
      shadowColor: ArsiranPalette.adapt(const Color(0xCC000000)),
      shape: RoundedRectangleBorder(
        borderRadius: topRadius,
        side: BorderSide(color: ArsiranPalette.adapt(const Color(0x1FFFFFFF))),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: fitContent ? MainAxisSize.min : MainAxisSize.max,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: ArsiranPalette.borderStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: titleWidget != null
                        ? DefaultTextStyle.merge(
                            style: TextStyle(
                              color: ArsiranPalette.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                            child: titleWidget!,
                          )
                        : Text(
                            title ?? '',
                            key: titleKey,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ArsiranPalette.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                  ),
                  _SheetCloseButton(key: closeKey, onTap: onClose),
                ],
              ),
            ),
            Container(
              height: 1,
              color: ArsiranPalette.adapt(const Color(0x1AFFFFFF)),
            ),
            if (fitContent)
              Flexible(fit: FlexFit.loose, child: body)
            else
              Expanded(child: body),
            if (footer != null) ...[
              Container(
                height: 1,
                color: ArsiranPalette.adapt(const Color(0x1AFFFFFF)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: footer!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SheetCloseButton extends StatelessWidget {
  const _SheetCloseButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Close',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          child: Icon(
            LucideIcons.x,
            size: 20,
            color: ArsiranPalette.adapt(const Color(0xFFCBD5E1)),
          ),
        ),
      ),
    );
  }
}
