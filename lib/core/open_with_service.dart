import 'package:flutter/services.dart';

/// Receives files opened with the app from the operating system
/// (Android ACTION_VIEW / ACTION_SEND, with a graceful no-op elsewhere).
class OpenWithService {
  const OpenWithService();

  static const MethodChannel _channel =
      MethodChannel('com.kodebineri.arsiran.draw/open_with');

  Future<List<String>> initialFiles() async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        'getPendingFiles',
      );
      if (result == null) return const [];
      return result.whereType<String>().toList();
    } on MissingPluginException {
      return const [];
    } catch (_) {
      return const [];
    }
  }

  void setFileHandler(void Function(List<String> paths)? handler) {
    if (handler == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openFiles') {
        final args = call.arguments;
        if (args is List) {
          handler(args.whereType<String>().toList());
        }
      }
      return null;
    });
  }
}
