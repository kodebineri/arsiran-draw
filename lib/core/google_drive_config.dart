import 'env_config.dart';

/// Google Drive OAuth and REST configuration.
///
/// Provide the OAuth client IDs at build time:
///
/// ```text
/// flutter run \
///   --dart-define=GOOGLE_DRIVE_SERVER_CLIENT_ID=<web-client-id>.apps.googleusercontent.com \
///   --dart-define=GOOGLE_DRIVE_IOS_CLIENT_ID=<ios-client-id>.apps.googleusercontent.com
/// ```
///
/// Android can alternatively use a `google-services.json` with a web OAuth
/// client entry instead of `GOOGLE_DRIVE_SERVER_CLIENT_ID`.
class GoogleDriveConfig {
  const GoogleDriveConfig._();

  /// Whether Google Drive actions are exposed in the app UI.
  ///
  /// Disabled by default until Google OAuth restricted-scope verification for
  /// `drive.readonly` is approved. Set `GOOGLE_DRIVE_ENABLED=true` in `.env`
  /// (or `--dart-define=GOOGLE_DRIVE_ENABLED=true`) for internal/testing
  /// builds only.
  static bool get enabled {
    final raw = EnvConfig.read(
      'GOOGLE_DRIVE_ENABLED',
      fallback: const String.fromEnvironment('GOOGLE_DRIVE_ENABLED'),
    ).trim().toLowerCase();
    return raw == 'true' || raw == '1' || raw == 'yes';
  }

  /// Web OAuth client ID used as the Android `serverClientId`.
  static String get serverClientId => EnvConfig.read(
        'GOOGLE_DRIVE_SERVER_CLIENT_ID',
        fallback: const String.fromEnvironment('GOOGLE_DRIVE_SERVER_CLIENT_ID'),
      );

  /// iOS OAuth client ID (can also be configured with `GIDClientID` in
  /// `ios/Runner/Info.plist`).
  static String get iosClientId => EnvConfig.read(
        'GOOGLE_DRIVE_IOS_CLIENT_ID',
        fallback: const String.fromEnvironment('GOOGLE_DRIVE_IOS_CLIENT_ID'),
      );

  /// Minimal scopes needed to browse/open Drive files and upload exports.
  ///
  /// `drive.readonly` allows browsing and downloading files the user chooses;
  /// `drive.file` allows creating/updating files uploaded by this app.
  static const List<String> scopes = [
    'https://www.googleapis.com/auth/drive.readonly',
    'https://www.googleapis.com/auth/drive.file',
  ];

  static const String appFolderName = 'Arsiran Draw';
  static const String driveApiBase = 'https://www.googleapis.com/drive/v3';
  static const String driveUploadBase =
      'https://www.googleapis.com/upload/drive/v3';

  /// File extensions accepted by Open from Google Drive.
  static const List<String> openExtensions = [
    'json',
    'svg',
    'pdf',
    'ai',
    'eps',
    'psd',
    'png',
    'jpg',
    'jpeg',
    'webp',
    'gif',
    'bmp',
  ];

  /// File extensions accepted by Google Drive insertion via Insert Image.
  static const List<String> insertExtensions = [
    'svg',
    'pdf',
    'ai',
    'eps',
    'psd',
    'png',
    'jpg',
    'jpeg',
    'webp',
    'gif',
    'bmp',
  ];
}
