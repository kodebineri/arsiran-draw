import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Loads configurable public client IDs/keys from the bundled `.env` asset.
///
/// Copy `.env.example` to `.env` and fill in your values. `.env` is ignored by
/// Git; `.env.example` is committed as a template. Values are fallbacks to
/// compile-time `--dart-define` values and built-in defaults so widget tests
/// and clean builds without a `.env` file still work.
class EnvConfig {
  const EnvConfig._();

  static const String fileName = '.env';
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    try {
      await dotenv.load(fileName: fileName, isOptional: true);
    } catch (error) {
      debugPrint(
        'EnvConfig: could not load $fileName ($error). '
        'Falling back to built-in defaults.',
      );
    }
    _loaded = true;
  }

  static String read(String key, {String fallback = ''}) {
    if (dotenv.isInitialized) {
      final value = dotenv.env[key]?.trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return fallback.trim();
  }
}
