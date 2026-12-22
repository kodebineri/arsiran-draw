import 'package:flutter/services.dart';

enum DragDropEventType { hover, leave, drop }

class DragDropEvent {
  const DragDropEvent({
    required this.type,
    this.position = Offset.zero,
    this.paths = const [],
  });

  final DragDropEventType type;

  /// Logical position in Flutter view coordinates.
  final Offset position;

  /// Local paths prepared by the platform on drop.
  final List<String> paths;
}

typedef DragDropHandler = void Function(DragDropEvent event);

/// Bridges native external file drag-and-drop into the Flutter app.
class DragDropService {
  const DragDropService();

  static const MethodChannel _channel =
      MethodChannel('com.kodebineri.arsiran.draw/drag_drop');

  void setHandler(DragDropHandler? handler) {
    if (handler == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'dragEvent') return null;
      final args = call.arguments;
      if (args is! Map) return null;
      final rawType = args['type']?.toString();
      final DragDropEventType? type = switch (rawType) {
        'hover' => DragDropEventType.hover,
        'leave' => DragDropEventType.leave,
        'drop' => DragDropEventType.drop,
        _ => null,
      };
      if (type == null) return null;
      final x = (args['x'] as num?)?.toDouble() ?? 0;
      final y = (args['y'] as num?)?.toDouble() ?? 0;
      final rawPaths = args['paths'];
      final paths = rawPaths is List
          ? rawPaths
              .whereType<String>()
              .where((path) => path.trim().isNotEmpty)
              .toList()
          : const <String>[];
      handler(DragDropEvent(
        type: type,
        position: Offset(x, y),
        paths: paths,
      ));
      return null;
    });
  }
}
