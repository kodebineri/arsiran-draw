/// Canonical order and identifiers for every customizable editor toolbar
/// button. Tool ids match [ToolId.name]; action/modifier ids are stable keys
/// also used by the settings UI.
const List<String> allToolbarItemIds = <String>[
  'select',
  'node',
  'perspective',
  'pen',
  'pencil',
  'brush',
  'rect',
  'ellipse',
  'polygon',
  'star',
  'spiral',
  'line',
  'text',
  'button',
  'connector',
  'image',
  'freeAsset',
  'fill',
  'eyedropper',
  'pan',
  'constrain',
  'stylusPen',
];

String toolbarItemLabel(String id) => switch (id) {
      'select' => 'Select',
      'node' => 'Edit Curve',
      'perspective' => 'Perspective',
      'pen' => 'Pen Tool',
      'pencil' => 'Pencil',
      'brush' => 'Brush',
      'rect' => 'Rectangle',
      'ellipse' => 'Ellipse',
      'polygon' => 'Polygon',
      'star' => 'Star',
      'spiral' => 'Spiral',
      'line' => 'Line',
      'text' => 'Text',
      'button' => 'Insert Button',
      'connector' => 'Insert Connector Arrow',
      'image' => 'Insert Image',
      'freeAsset' => 'Insert Free Asset',
      'fill' => 'Fill',
      'eyedropper' => 'Sample',
      'pan' => 'Pan',
      'constrain' => '1:1 Constrain',
      'stylusPen' => 'Palm Rejection (Beta)',
      _ => id,
    };

List<String> normalizeToolbarItemIds(Iterable<String> ids) {
  final enabled = ids.where(allToolbarItemIds.contains).toSet();
  return <String>[
    for (final id in allToolbarItemIds)
      if (enabled.contains(id)) id,
  ];
}
