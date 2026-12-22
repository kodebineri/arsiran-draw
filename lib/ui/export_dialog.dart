import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';

import '../core/file_service.dart';
import '../core/units.dart';
import '../models/vector.dart';

class ExportRequest {
  ExportRequest({
    required this.format,
    required this.dpi,
    this.action = ExportAction.save,
  });

  final ExportFormat format;
  final double dpi;
  final ExportAction action;
}

Future<ExportRequest?> showExportDialog(
  BuildContext context, {
  required VectorDocument doc,
}) {
  return showDialog<ExportRequest>(
    context: context,
    builder: (_) => _ExportDialog(doc: doc),
  );
}

class _ExportDialog extends StatefulWidget {
  const _ExportDialog({required this.doc});

  final VectorDocument doc;

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  static final List<double> _dpiPresets = [72, 96, 150, 300, 600, 1200];

  late final TextEditingController _dpiController;
  ExportFormat _format = ExportFormat.png;

  @override
  void initState() {
    super.initState();
    _dpiController = TextEditingController(
      text: formatDimensionValue(sanitizeDpi(widget.doc.artboard.dpi)),
    );
  }

  @override
  void dispose() {
    _dpiController.dispose();
    super.dispose();
  }

  double? get _parsedDpi {
    final value = double.tryParse(_dpiController.text.trim());
    if (value == null || !value.isFinite || value < 36 || value > 2400) {
      return null;
    }
    return value;
  }

  void _setDpi(double value) {
    setState(() {
      _dpiController.text = formatDimensionValue(value);
      _dpiController.selection = TextSelection.collapsed(
        offset: _dpiController.text.length,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final artboard = widget.doc.artboard;
    final dpi = _parsedDpi ?? sanitizeDpi(artboard.dpi);
    final dims = exportPixelDimensions(artboard, dpi);
    final physical = formatPhysicalDimensions(artboard);

    String summary;
    if (_format == ExportFormat.json) {
      summary = 'Arsiran Draw project data · layers, objects, styles, and templates';
    } else if (_format == ExportFormat.pdf) {
      summary =
          'Page $physical · embedded raster ${dims.width} × ${dims.height} px';
    } else if (_format == ExportFormat.svg) {
      summary = '${dims.width} × ${dims.height} px viewport · vector output';
    } else if (_format == ExportFormat.html) {
      summary =
          '${dims.width} × ${dims.height} px viewport · HTML + CSS styled vector output';
    } else {
      summary = '${dims.width} × ${dims.height} px · $physical · ${dpi.round()} DPI';
    }

    return AlertDialog(
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
      ),
      title: Text(
        'Export Artwork',
        style: TextStyle(
          color: ArsiranPalette.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFamily: 'Plus Jakarta Sans',
        ),
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: ArsiranPalette.adapt(Color(0x40000000)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.doc.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ArsiranPalette.white,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      '$physical · project ${sanitizeDpi(artboard.dpi).round()} DPI',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16),
              Text(
                'Format',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = (constraints.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _formatCard(
                        cardWidth,
                        ExportFormat.svg,
                        'SVG',
                        'Vector · scalable',
                        LucideIcons.fileCode,
                      ),
                      _formatCard(
                        cardWidth,
                        ExportFormat.pdf,
                        'PDF',
                        'Print · physical page',
                        LucideIcons.fileText,
                      ),
                      _formatCard(
                        cardWidth,
                        ExportFormat.png,
                        'PNG',
                        'Lossless · transparency',
                        LucideIcons.image,
                      ),
                      _formatCard(
                        cardWidth,
                        ExportFormat.jpg,
                        'JPG',
                        'Compact · white background',
                        LucideIcons.fileImage,
                      ),
                      _formatCard(
                        cardWidth,
                        ExportFormat.html,
                        'HTML',
                        'Web · styled with CSS',
                        LucideIcons.globe,
                      ),
                      _formatCard(
                        cardWidth,
                        ExportFormat.json,
                        'JSON',
                        'Editable project file',
                        LucideIcons.fileJson,
                      ),
                    ],
                  );
                },
              ),
              SizedBox(height: 16),
              if (_format != ExportFormat.json) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Export DPI',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 108,
                      height: 38,
                      child: TextField(
                        key: ValueKey('export-dpi-field'),
                        controller: _dpiController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.right,
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: _parsedDpi == null
                              ? ArsiranPalette.adapt(Color(0xFFFDA4AF))
                              : ArsiranPalette.white,
                          fontFamily: 'JetBrains Mono',
                        ),
                        decoration: InputDecoration(
                          suffixText: 'DPI',
                          suffixStyle: TextStyle(
                            fontSize: 10.5,
                            color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                            fontFamily: 'JetBrains Mono',
                          ),
                          filled: true,
                          fillColor: ArsiranPalette.adapt(Color(0x4D000000)),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: _parsedDpi == null
                                  ? ArsiranPalette.adapt(Color(0xAAFB7185))
                                  : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                              color: _parsedDpi == null
                                  ? ArsiranPalette.adapt(Color(0xFFFB7185))
                                  : ArsiranPalette.adapt(Color(0xFF4F7DF3)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final preset in _dpiPresets)
                      _dpiChip(preset),
                  ],
                ),
                if (_parsedDpi == null)
                  Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Enter a DPI between 36 and 2400.',
                      style: TextStyle(
                        fontSize: 11,
                        color: ArsiranPalette.adapt(Color(0xFFFDA4AF)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                if (_format == ExportFormat.pdf ||
                    _format == ExportFormat.png ||
                    _format == ExportFormat.jpg)
                  Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Raster dimensions are capped at 8192 px on the longest side.',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: ArsiranPalette.adapt(Color(0xFF64748B)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ),
                SizedBox(height: 12),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: ArsiranPalette.adapt(Color(0x334F7DF3)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ArsiranPalette.adapt(Color(0x404F7DF3))),
                  ),
                  child: Text(
                    summary,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                      fontFamily: 'JetBrains Mono',
                    ),
                  ),
                ),
              ] else ...[
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: ArsiranPalette.adapt(Color(0x334F7DF3)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ArsiranPalette.adapt(Color(0x404F7DF3))),
                  ),
                  child: Text(
                    summary,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                      fontFamily: 'Plus Jakarta Sans',
                    ),
                  ),
                ),
              ],
              if (widget.doc.attributions.isNotEmpty) ...[
                SizedBox(height: 12),
                Container(
                  key: ValueKey('export-attributions'),
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ArsiranPalette.adapt(Color(0x40000000)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ArsiranPalette.adapt(Color(0x1AFFFFFF))),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            LucideIcons.fileText,
                            size: 14,
                            color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                          ),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Asset credits (${widget.doc.attributions.length})',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                                fontFamily: 'Plus Jakarta Sans',
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 6),
                      for (final attribution in widget.doc.attributions)
                        Padding(
                          padding: EdgeInsets.only(bottom: 4),
                          child: Text(
                            attribution.creditLine.trim().isEmpty
                                ? attribution.title
                                : attribution.creditLine,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                              fontFamily: 'Plus Jakarta Sans',
                            ),
                          ),
                        ),
                      SizedBox(height: 2),
                      Text(
                        'Full source and license metadata is included in JSON export; framed credit captions stay visible in the exported artwork.',
                        style: TextStyle(
                          fontSize: 10,
                          height: 1.35,
                          color: ArsiranPalette.adapt(Color(0xFF64748B)),
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: ArsiranPalette.secondaryText,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text('Cancel'),
        ),
        OutlinedButton.icon(
          key: ValueKey('export-share'),
          onPressed: _format == ExportFormat.json || _parsedDpi != null
              ? () => Navigator.of(context).pop(
                    ExportRequest(
                      format: _format,
                      dpi: dpi,
                      action: ExportAction.share,
                    ),
                  )
              : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: ArsiranPalette.accent,
            disabledForegroundColor: ArsiranPalette.mutedText,
            side: BorderSide(color: ArsiranPalette.adapt(Color(0x994F7DF3))),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: Icon(LucideIcons.share2, size: 16),
          label: Text('Share'),
        ),
        FilledButton.icon(
          key: ValueKey('export-confirm'),
          onPressed: _format == ExportFormat.json || _parsedDpi != null
              ? () => Navigator.of(context).pop(
                    ExportRequest(
                      format: _format,
                      dpi: dpi,
                      action: ExportAction.save,
                    ),
                  )
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: ArsiranPalette.accent,
            foregroundColor: ArsiranPalette.onAccent,
            disabledBackgroundColor: ArsiranPalette.adapt(Color(0x334F7DF3)),
            disabledForegroundColor: ArsiranPalette.mutedText,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: Icon(LucideIcons.save, size: 16),
          label: Text('Export'),
        ),
      ],
    );
  }

  Widget _formatCard(
    double width,
    ExportFormat format,
    String label,
    String detail,
    IconData icon,
  ) {
    final selected = _format == format;
    return SizedBox(
      width: width,
      child: InkWell(
        key: ValueKey('export-format-${format.name}'),
        onTap: () => setState(() => _format = format),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 64,
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? ArsiranPalette.adapt(Color(0x264F7DF3))
                : ArsiranPalette.adapt(Color(0x40000000)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? ArsiranPalette.adapt(Color(0xAA4F7DF3))
                  : ArsiranPalette.adapt(Color(0x1FFFFFFF)),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: selected
                      ? ArsiranPalette.adapt(Color(0x334F7DF3))
                      : ArsiranPalette.adapt(Color(0x14FFFFFF)),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? ArsiranPalette.adapt(Color(0xFF7DA2FF))
                      : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                ),
              ),
              SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? ArsiranPalette.white
                            : ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.2,
                        color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(
                  LucideIcons.check,
                  size: 14,
                  color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dpiChip(double value) {
    final selected = _parsedDpi == value;
    return InkWell(
      onTap: () => _setDpi(value),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 32,
        padding: EdgeInsets.symmetric(horizontal: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? ArsiranPalette.adapt(Color(0xFF4F7DF3)) : ArsiranPalette.adapt(Color(0x14FFFFFF)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          '${value.round()}',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? ArsiranPalette.onAccent : ArsiranPalette.adapt(Color(0xFFCBD5E1)),
            fontFamily: 'JetBrains Mono',
          ),
        ),
      ),
    );
  }
}
