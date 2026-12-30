import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';

import '../core/boolean_ops.dart';
import '../core/group_mask.dart';
import '../models/vector.dart';
import '../state/studio_controller.dart';
import 'boolean_icon.dart';
import 'visual_effects.dart';

class ContextMenuLayer extends StatelessWidget {
  const ContextMenuLayer({
    super.key,
    required this.controller,
    required this.onEditText,
    required this.onRename,
    this.onExportSelection,
  });

  final StudioController controller;
  final ValueChanged<VectorObject> onEditText;
  final ValueChanged<VectorObject> onRename;
  final VoidCallback? onExportSelection;

  @override
  Widget build(BuildContext context) {
    final menu = controller.contextMenu;
    if (menu == null) return SizedBox.shrink();

    final c = controller;
    final selected = c.selectedObjects;
    final hasSelection = selected.isNotEmpty;
    final single = c.selectedObject;
    final allLocked = hasSelection && selected.every((o) => o.locked);
    final canEditSingleText = single != null &&
        (single is TextObject || single is ButtonObject) &&
        !single.locked;
    final canBoolean = canApplyBoolean(selected);
    final canGroup = canGroupObjects(selected);
    final canUngroup = canUngroupObjects(selected);
    final canReleaseMask = c.canReleaseSelectedClips;
    final canBreakApart = c.canBreakApartSelectedCurves;
    final hasClipboard = c.clipboardObjects.isNotEmpty;

    final menuWidth = 236.0;
    final estimatedHeight = hasSelection
        ? 500 +
            (onExportSelection != null ? 44 : 0) +
            (canEditSingleText ? 44 : 0) +
            (canBoolean ? 74 : 0) +
            (canReleaseMask ? 44 : 0) +
            (canGroup ? 44 : 0) +
            (canUngroup ? 44 : 0) +
            (canBreakApart ? 44 : 0)
        : 112;
    final view = MediaQuery.sizeOf(context);
    final pad = 12.0;
    final left = menu.screenPosition.dx
        .clamp(pad, (view.width - menuWidth - pad).clamp(pad, double.infinity))
        .toDouble();
    final top = menu.screenPosition.dy
        .clamp(pad, (view.height - estimatedHeight - pad).clamp(pad, double.infinity))
        .toDouble();
    final showShortcuts = view.width >= 640;

    final headerLabel = selected.length > 1
        ? '${selected.length} Objects'
        : selected.length == 1
            ? selected[0].name
            : 'Canvas';

    void runAndClose(VoidCallback action) {
      c.closeContextMenu();
      action();
    }

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          c.closeContextMenu();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: c.closeContextMenu,
              onSecondaryTap: c.closeContextMenu,
              child: ColoredBox(color: ArsiranPalette.adapt(Color(0x00000000))),
            ),
          ),
          Positioned(
            left: left,
            top: top,
            width: menuWidth,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AdaptiveBackdropFilter(
                blurSigma: 12,
                child: Container(
                  padding: EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: ArsiranVisualEffects.enabled
                        ? ArsiranPalette.adapt(Color(0xF2191C23))
                        : ArsiranPalette.dialogSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: ArsiranPalette.adapt(Color(0x24FFFFFF))),
                    boxShadow: ArsiranVisualEffects.enabled
                        ? [
                            BoxShadow(
                              color: ArsiranPalette.adapt(Color(0xCC000000)),
                              blurRadius: 40,
                              offset: Offset(0, 18),
                            ),
                          ]
                        : const [],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(12, 5, 12, 5),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                headerLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: ArsiranPalette.white,
                                  fontFamily: 'Plus Jakarta Sans',
                                ),
                              ),
                            ),
                            if (allLocked)
                              Text(
                                'Locked',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: ArsiranPalette.adapt(Color(0xFFFBBF24)),
                                  fontFamily: 'Plus Jakarta Sans',
                                ),
                              ),
                          ],
                        ),
                      ),
                      _menuDivider(),
                      if (canEditSingleText)
                        _MenuButton(
                          icon: LucideIcons.type,
                          label: single is ButtonObject
                              ? 'Edit Button Label'
                              : 'Edit Text',
                          accent: true,
                          onTap: () => runAndClose(() {
                            onEditText(single);
                          }),
                        ),
                      if (single != null && !single.locked)
                        _MenuButton(
                          icon: LucideIcons.pencil,
                          label: 'Rename',
                          onTap: () => runAndClose(() {
                            onRename(single);
                          }),
                        ),
                      if (hasSelection)
                        _MenuButton(
                          icon: LucideIcons.clipboardCopy,
                          label: 'Copy',
                          shortcut: showShortcuts ? 'Ctrl+C' : null,
                          onTap: () => runAndClose(c.copySelected),
                        ),
                      _MenuButton(
                        icon: LucideIcons.clipboardPaste,
                        label: 'Paste',
                        shortcut: showShortcuts ? 'Ctrl+V' : null,
                        disabled: !hasClipboard,
                        onTap: () => runAndClose(
                          () => c.paste(atWorldPoint: menu.worldPoint),
                        ),
                      ),
                      if (hasSelection) ...[
                        _MenuButton(
                          icon: LucideIcons.copy,
                          label: 'Duplicate',
                          shortcut: showShortcuts ? 'Ctrl+D' : null,
                          onTap: () => runAndClose(c.duplicateSelected),
                        ),
                        if (onExportSelection != null)
                          _MenuButton(
                            icon: LucideIcons.download,
                            label: 'Export Selection…',
                            accent: true,
                            onTap: () => runAndClose(onExportSelection!),
                          ),
                        _MenuButton(
                          icon: LucideIcons.checkSquare,
                          label: c.multiSelectMode
                              ? 'Exit Select Multiple'
                              : 'Select Multiple',
                          accent: c.multiSelectMode,
                          iconAccent: true,
                          onTap: () => runAndClose(c.toggleMultiSelect),
                        ),
                        if (canGroup)
                          _MenuButton(
                            icon: LucideIcons.group,
                            label: 'Group',
                            shortcut: showShortcuts ? 'Ctrl+G' : null,
                            violet: true,
                            onTap: () => runAndClose(c.groupSelected),
                          ),
                        if (canUngroup)
                          _MenuButton(
                            icon: LucideIcons.ungroup,
                            label: 'Ungroup',
                            shortcut: showShortcuts ? 'Ctrl+Shift+G' : null,
                            violet: true,
                            onTap: () => runAndClose(c.ungroupSelected),
                          ),
                        if (canBreakApart)
                          _MenuButton(
                            icon: LucideIcons.scissors,
                            label: 'Break Apart',
                            onTap: () =>
                                runAndClose(c.breakApartSelectedCurves),
                          ),
                        if (canReleaseMask)
                          _MenuButton(
                            icon: LucideIcons.link2Off,
                            label: 'Release from Mask',
                            cyan: true,
                            onTap: () => runAndClose(c.releaseSelectedClips),
                          ),
                        if (canBoolean) ...[
                          _menuDivider(),
                          Padding(
                            padding: EdgeInsets.fromLTRB(8, 4, 8, 4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: EdgeInsets.fromLTRB(4, 0, 4, 4),
                                  child: Text(
                                    'BOOLEAN',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.8,
                                      color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                                      fontFamily: 'Plus Jakarta Sans',
                                    ),
                                  ),
                                ),
                                Row(
                                  children: [
                                    for (var i = 0; i < BooleanOpType.values.length; i++) ...[
                                      Expanded(
                                        child: _BooleanMenuButton(
                                          op: BooleanOpType.values[i],
                                          onTap: () => runAndClose(
                                            () => c.booleanOp(BooleanOpType.values[i]),
                                          ),
                                        ),
                                      ),
                                      if (i < BooleanOpType.values.length - 1)
                                        SizedBox(width: 4),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                        _menuDivider(),
                        _MenuButton(
                          icon: LucideIcons.arrowUpToLine,
                          label: 'Move to Front',
                          onTap: () => runAndClose(() => c.moveSelectedOrder('front')),
                        ),
                        _MenuButton(
                          icon: LucideIcons.arrowUp,
                          label: 'Bring Forward',
                          onTap: () => runAndClose(() => c.moveSelectedOrder('up')),
                        ),
                        _MenuButton(
                          icon: LucideIcons.arrowDown,
                          label: 'Send Backward',
                          onTap: () => runAndClose(() => c.moveSelectedOrder('down')),
                        ),
                        _MenuButton(
                          icon: LucideIcons.arrowDownToLine,
                          label: 'Send to Back',
                          onTap: () => runAndClose(() => c.moveSelectedOrder('back')),
                        ),
                        _MenuButton(
                          icon: allLocked ? LucideIcons.unlock : LucideIcons.lock,
                          label: allLocked ? 'Unlock' : 'Lock',
                          iconColor: allLocked
                              ? ArsiranPalette.adapt(Color(0xFFFBBF24))
                              : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                          onTap: () => runAndClose(c.toggleLockSelected),
                        ),
                        _menuDivider(),
                        _MenuButton(
                          icon: LucideIcons.trash2,
                          label: 'Delete',
                          danger: true,
                          onTap: () => runAndClose(c.deleteSelected),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuDivider() => Container(
        height: 1,
        margin: EdgeInsets.symmetric(vertical: 2),
        color: ArsiranPalette.adapt(Color(0x1AFFFFFF)),
      );
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.shortcut,
    this.disabled = false,
    this.accent = false,
    this.iconAccent = false,
    this.violet = false,
    this.cyan = false,
    this.danger = false,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? shortcut;
  final bool disabled;
  final bool accent;
  final bool iconAccent;
  final bool violet;
  final bool cyan;
  final bool danger;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    Color foreground = ArsiranPalette.adapt(Color(0xFFE2E8F0));
    Color resolvedIconColor = iconColor ?? ArsiranPalette.adapt(Color(0xFFCBD5E1));
    if (accent) {
      foreground = ArsiranPalette.adapt(Color(0xFF7DA2FF));
      if (iconColor == null) resolvedIconColor = ArsiranPalette.adapt(Color(0xFF7DA2FF));
    } else if (violet) {
      foreground = ArsiranPalette.adapt(Color(0xFFC4B5FD));
      if (iconColor == null) resolvedIconColor = ArsiranPalette.adapt(Color(0xFFC4B5FD));
    } else if (cyan) {
      foreground = ArsiranPalette.adapt(Color(0xFF67E8F9));
      if (iconColor == null) resolvedIconColor = ArsiranPalette.adapt(Color(0xFF67E8F9));
    } else if (danger) {
      foreground = ArsiranPalette.adapt(Color(0xFFFDA4AF));
      if (iconColor == null) resolvedIconColor = ArsiranPalette.adapt(Color(0xFFFDA4AF));
    }
    if (iconAccent && iconColor == null) {
      resolvedIconColor = ArsiranPalette.adapt(Color(0xFF7DA2FF));
    }
    return Opacity(
      opacity: disabled ? 0.35 : 1,
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: BoxConstraints(minHeight: 42),
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Icon(icon, size: 16, color: resolvedIconColor),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: foreground,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
              if (shortcut != null)
                Text(
                  shortcut!,
                  style: TextStyle(
                    fontSize: 10,
                    color: ArsiranPalette.adapt(Color(0xFF64748B)),
                    fontFamily: 'JetBrains Mono',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BooleanMenuButton extends StatelessWidget {
  const _BooleanMenuButton({required this.op, required this.onTap});

  final BooleanOpType op;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = switch (op) {
      BooleanOpType.union => 'Union',
      BooleanOpType.subtract => 'Subtract',
      BooleanOpType.intersect => 'Intersect',
      BooleanOpType.exclude => 'Exclude',
    };
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 40,
          decoration: BoxDecoration(
            color: ArsiranPalette.adapt(Color(0x0FFFFFFF)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              BooleanIcon(op: op, size: 14, color: ArsiranPalette.adapt(Color(0xFF7DA2FF))),
              SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
