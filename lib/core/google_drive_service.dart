import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'google_drive_config.dart';

/// A file or folder returned from the Google Drive REST API.
class GoogleDriveFile {
  const GoogleDriveFile({
    required this.id,
    required this.name,
    required this.mimeType,
    this.size,
    this.modifiedTime,
  });

  final String id;
  final String name;
  final String mimeType;
  final int? size;
  final DateTime? modifiedTime;

  bool get isFolder => mimeType == 'application/vnd.google-apps.folder';

  String get extension {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  String get baseName {
    final dot = name.lastIndexOf('.');
    return dot <= 0 ? name : name.substring(0, dot);
  }

  factory GoogleDriveFile.fromJson(Map<String, dynamic> json) {
    final rawSize = json['size'];
    final size = rawSize is int
        ? rawSize
        : rawSize is String
            ? int.tryParse(rawSize)
            : null;
    final rawModified = json['modifiedTime'];
    return GoogleDriveFile(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Untitled').toString(),
      mimeType: (json['mimeType'] ?? 'application/octet-stream').toString(),
      size: size,
      modifiedTime:
          rawModified is String ? DateTime.tryParse(rawModified) : null,
    );
  }
}

/// A linked Google account shown in Settings while Drive access is active.
class GoogleDriveAccountInfo {
  const GoogleDriveAccountInfo({required this.email, this.displayName});

  final String email;
  final String? displayName;

  String get label {
    final name = displayName?.trim() ?? '';
    return name.isEmpty ? email : name;
  }
}

/// User-facing Google Drive failure with enough context for a friendly toast.
class GoogleDriveException implements Exception {
  const GoogleDriveException(
    this.message, {
    this.cancelled = false,
    this.notConfigured = false,
  });

  final String message;
  final bool cancelled;
  final bool notConfigured;

  @override
  String toString() => message;
}

/// Injectable Google Drive abstraction so editor tests never touch OAuth or
/// the network.
abstract class GoogleDriveService {
  bool get isAvailable;

  /// Lists folders and files matching the requested extensions. When [query]
  /// is non-empty, searches across Drive instead of only [folderId].
  Future<List<GoogleDriveFile>> listFiles({
    String? folderId,
    String query,
    required List<String> extensions,
    bool foldersOnly = false,
  });

  Future<Uint8List> downloadFile(GoogleDriveFile file);

  /// Ensures an app-owned folder named `Arsiran Draw` exists and returns its
  /// id.
  Future<String?> ensureAppFolderId();

  Future<GoogleDriveFile> uploadFile({
    required String filename,
    required Uint8List bytes,
    required String mimeType,
    String? folderId,
  });

  /// Returns the currently linked Google account without showing sign-in UI,
  /// or null when no account is linked.
  Future<GoogleDriveAccountInfo?> currentAccount();

  Future<void> signOut();
}

class UnavailableGoogleDriveService implements GoogleDriveService {
  const UnavailableGoogleDriveService();

  @override
  bool get isAvailable => false;

  GoogleDriveException _unavailable() => const GoogleDriveException(
        'Google Drive is available in the Android and iOS apps.',
      );

  @override
  Future<List<GoogleDriveFile>> listFiles({
    String? folderId,
    String query = '',
    required List<String> extensions,
    bool foldersOnly = false,
  }) async =>
      throw _unavailable();

  @override
  Future<Uint8List> downloadFile(GoogleDriveFile file) async =>
      throw _unavailable();

  @override
  Future<String?> ensureAppFolderId() async => throw _unavailable();

  @override
  Future<GoogleDriveFile> uploadFile({
    required String filename,
    required Uint8List bytes,
    required String mimeType,
    String? folderId,
  }) async =>
      throw _unavailable();

  @override
  Future<GoogleDriveAccountInfo?> currentAccount() async => null;

  @override
  Future<void> signOut() async {}
}

bool isGoogleDrivePlatformSupported() {
  if (!GoogleDriveConfig.enabled) return false;
  if (kIsWeb) return false;
  if (Platform.environment['FLUTTER_TEST'] == 'true') return false;
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}

GoogleDriveService createDefaultGoogleDriveService() {
  if (!isGoogleDrivePlatformSupported()) {
    return const UnavailableGoogleDriveService();
  }
  return GoogleSignInGoogleDriveService();
}

/// Production implementation using google_sign_in 7.x plus the Drive REST API.
class GoogleSignInGoogleDriveService implements GoogleDriveService {
  final http.Client _http = http.Client();
  bool _initialized = false;
  GoogleSignInAccount? _account;

  @override
  bool get isAvailable => isGoogleDrivePlatformSupported();

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    final serverClientId = GoogleDriveConfig.serverClientId.trim();
    final iosClientId = GoogleDriveConfig.iosClientId.trim();
    try {
      await GoogleSignIn.instance.initialize(
        clientId: isIOS && iosClientId.isNotEmpty ? iosClientId : null,
        serverClientId:
            isAndroid && serverClientId.isNotEmpty ? serverClientId : null,
      );
      _initialized = true;
    } on GoogleSignInException catch (error) {
      debugPrint('Google Sign-In initialize failed: $error');
      throw GoogleDriveException(
        'Google Drive sign-in is not configured in this build.',
        notConfigured: true,
      );
    } catch (error) {
      debugPrint('Google Sign-In initialize failed: $error');
      throw GoogleDriveException(
        'Google Drive sign-in is not configured in this build.',
        notConfigured: true,
      );
    }
  }

  GoogleDriveException _mapSignInError(GoogleSignInException error) {
    if (error.code == GoogleSignInExceptionCode.canceled) {
      return const GoogleDriveException('Google sign-in cancelled.',
          cancelled: true);
    }
    final detail = error.description?.trim() ?? '';
    final detailLower = detail.toLowerCase();
    final developerConsoleError = detail.contains('28444') ||
        detailLower.contains('developer console');
    if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
        error.code == GoogleSignInExceptionCode.providerConfigurationError ||
        developerConsoleError) {
      debugPrint('Google Sign-In configuration error: $error');
      return const GoogleDriveException(
        'Google Drive sign-in is not configured for this build. Add an Android OAuth client for package com.kodebineri.arsiran.draw with this build SHA-1, and put the Web OAuth client ID in .env as GOOGLE_DRIVE_SERVER_CLIENT_ID.',
        notConfigured: true,
      );
    }
    return GoogleDriveException(
      detail.isEmpty
          ? 'Could not sign in to Google Drive.'
          : 'Could not sign in to Google Drive: $detail',
    );
  }

  Future<GoogleSignInAccount> _ensureAccount() async {
    await _ensureInitialized();
    final cached = _account;
    if (cached != null) return cached;
    try {
      final lightweight =
          GoogleSignIn.instance.attemptLightweightAuthentication();
      if (lightweight != null) {
        final account = await lightweight;
        if (account != null) {
          _account = account;
          return account;
        }
      }
      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        throw const GoogleDriveException(
          'Google Drive sign-in is not available on this device.',
        );
      }
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: GoogleDriveConfig.scopes,
      );
      _account = account;
      return account;
    } on GoogleSignInException catch (error) {
      throw _mapSignInError(error);
    } on GoogleDriveException {
      rethrow;
    } catch (error) {
      debugPrint('Google Drive authentication failed: $error');
      throw const GoogleDriveException(
        'Could not sign in to Google Drive. Check your connection and try again.',
      );
    }
  }

  Future<Map<String, String>> _authHeaders({bool prompt = true}) async {
    final account = await _ensureAccount();
    try {
      final headers = await account.authorizationClient
          .authorizationHeaders(GoogleDriveConfig.scopes,
              promptIfNecessary: prompt);
      if (headers == null || headers['Authorization'] == null) {
        throw const GoogleDriveException(
          'Google Drive access permission is required to continue.',
        );
      }
      return headers;
    } on GoogleSignInException catch (error) {
      throw _mapSignInError(error);
    } on GoogleDriveException {
      rethrow;
    } catch (error) {
      debugPrint('Google Drive authorization failed: $error');
      throw const GoogleDriveException(
        'Could not authorize Google Drive access. Please try again.',
      );
    }
  }

  GoogleDriveException _mapHttpError(int statusCode, String body) {
    debugPrint('Google Drive HTTP $statusCode: $body');
    if (statusCode == 401) {
      return const GoogleDriveException(
        'Google Drive access expired. Please try again and allow Drive access.',
      );
    }
    if (statusCode == 403) {
      return const GoogleDriveException(
        'Google Drive denied access. Re-authorize and allow Drive access.',
      );
    }
    if (statusCode == 404) {
      return const GoogleDriveException(
        'That file was not found in Google Drive.',
      );
    }
    if (statusCode == 429) {
      return const GoogleDriveException(
        'Google Drive is busy right now. Try again in a moment.',
      );
    }
    return GoogleDriveException(
      'Google Drive request failed ($statusCode). Please try again.',
    );
  }

  Future<http.Response> _sendWithRetry(
    Future<http.Request> Function(Map<String, String> headers) build,
  ) async {
    Map<String, String>? lastHeaders;
    for (var attempt = 0; attempt < 2; attempt++) {
      final headers = await _authHeaders();
      lastHeaders = headers;
      final request = await build(headers);
      request.headers.addAll(headers);
      final response = await _send(request);
      if (response.statusCode == 401 && attempt == 0) {
        final token = (lastHeaders['Authorization'] ?? '')
            .replaceFirst(RegExp(r'^Bearer\s+'), '');
        final account = _account;
        if (token.isNotEmpty && account != null) {
          try {
            await account.authorizationClient
                .clearAuthorizationToken(accessToken: token);
          } catch (_) {}
        }
        _account = null;
        continue;
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _mapHttpError(response.statusCode, response.body);
      }
      return response;
    }
    throw const GoogleDriveException(
      'Google Drive access expired. Please try again.',
    );
  }

  Future<http.Response> _send(http.BaseRequest request) async {
    try {
      final streamed =
          await _http.send(request).timeout(const Duration(seconds: 90));
      return await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const GoogleDriveException(
        'Google Drive took too long to respond. Check your connection and try again.',
      );
    } on GoogleDriveException {
      rethrow;
    } catch (error) {
      debugPrint('Google Drive network error: $error');
      throw const GoogleDriveException(
        'Could not reach Google Drive. Check your connection and try again.',
      );
    }
  }

  String _escapeQuery(String value) =>
      value.replaceAll('\\', '\\\\').replaceAll("'", r"\'");

  Uri _apiUri(String path, [Map<String, String>? query]) => Uri.parse(
        '${GoogleDriveConfig.driveApiBase}$path',
      ).replace(queryParameters: query);

  @override
  Future<List<GoogleDriveFile>> listFiles({
    String? folderId,
    String query = '',
    required List<String> extensions,
    bool foldersOnly = false,
  }) async {
    final clauses = <String>['trashed = false'];
    final search = query.trim();
    if (search.isNotEmpty) {
      clauses.add("name contains '${_escapeQuery(search)}'");
    } else {
      final parent = (folderId == null || folderId.trim().isEmpty)
          ? 'root'
          : folderId.trim();
      clauses.add("'${_escapeQuery(parent)}' in parents");
    }
    if (foldersOnly) {
      clauses.add("mimeType = 'application/vnd.google-apps.folder'");
    } else if (extensions.isNotEmpty) {
      final extensionClauses = extensions
          .map((ext) => ext.trim().replaceFirst('.', '').toLowerCase())
          .where((ext) => ext.isNotEmpty)
          .map((ext) => "name contains '${_escapeQuery(ext)}'")
          .join(' or ');
      if (extensionClauses.isNotEmpty) {
        clauses.add(
          "(mimeType = 'application/vnd.google-apps.folder' or $extensionClauses)",
        );
      }
    }

    final files = <GoogleDriveFile>[];
    String? pageToken;
    for (var page = 0; page < 10; page++) {
      final params = <String, String>{
        'q': clauses.join(' and '),
        'spaces': 'drive',
        'pageSize': '100',
        'orderBy': 'folder,name_natural',
        'supportsAllDrives': 'true',
        'includeItemsFromAllDrives': 'true',
        'fields': 'nextPageToken,files(id,name,mimeType,size,modifiedTime)',
      };
      if (pageToken != null) params['pageToken'] = pageToken;
      final response = await _sendWithRetry(
        (_) async => http.Request('GET', _apiUri('/files', params)),
      );
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final rawFiles = decoded['files'];
        if (rawFiles is List) {
          for (final entry in rawFiles) {
            if (entry is Map) {
              final file = GoogleDriveFile.fromJson(
                Map<String, dynamic>.from(entry),
              );
              if (file.id.isNotEmpty) files.add(file);
            }
          }
        }
        final next = decoded['nextPageToken'];
        if (next is String && next.isNotEmpty) {
          pageToken = next;
        } else {
          pageToken = null;
        }
      }
      if (pageToken == null) break;
    }
    return files;
  }

  @override
  Future<Uint8List> downloadFile(GoogleDriveFile file) async {
    final response = await _sendWithRetry(
      (_) async => http.Request(
        'GET',
        _apiUri('/files/${Uri.encodeComponent(file.id)}', {
          'alt': 'media',
          'supportsAllDrives': 'true',
        }),
      ),
    );
    return response.bodyBytes;
  }

  @override
  Future<String?> ensureAppFolderId() async {
    final q = "mimeType = 'application/vnd.google-apps.folder' and "
        "name = '${_escapeQuery(GoogleDriveConfig.appFolderName)}' and "
        'trashed = false';
    final searchResponse = await _sendWithRetry(
      (_) async => http.Request(
        'GET',
        _apiUri('/files', {
          'q': q,
          'spaces': 'drive',
          'pageSize': '10',
          'supportsAllDrives': 'true',
          'includeItemsFromAllDrives': 'true',
          'fields': 'files(id,name,mimeType)',
        }),
      ),
    );
    final decoded = jsonDecode(searchResponse.body);
    if (decoded is Map && decoded['files'] is List) {
      final matches = decoded['files'] as List;
      if (matches.isNotEmpty && matches.first is Map) {
        final id = (matches.first as Map)['id'];
        if (id is String && id.isNotEmpty) return id;
      }
    }
    final createResponse = await _sendWithRetry(
      (_) async => http.Request('POST', _apiUri('/files', {
        'supportsAllDrives': 'true',
        'fields': 'id,name,mimeType',
      }))
        ..headers['Content-Type'] = 'application/json; charset=utf-8'
        ..body = jsonEncode({
          'name': GoogleDriveConfig.appFolderName,
          'mimeType': 'application/vnd.google-apps.folder',
        }),
    );
    final created = jsonDecode(createResponse.body);
    if (created is Map && created['id'] is String) {
      return created['id'] as String;
    }
    return null;
  }

  @override
  Future<GoogleDriveFile> uploadFile({
    required String filename,
    required Uint8List bytes,
    required String mimeType,
    String? folderId,
  }) async {
    final resolvedFolderId = folderId ?? await ensureAppFolderId();
    final metadata = <String, dynamic>{
      'name': filename,
      'mimeType': mimeType,
      if (resolvedFolderId != null) 'parents': [resolvedFolderId],
    };
    // Resumable upload: initialize an upload session with JSON metadata, then
    // PUT the raw bytes to the returned Location URL. This avoids brittle
    // hand-built multipart/related bodies (which Google rejects as malformed).
    final sessionResponse = await _sendWithRetry(
      (_) async => http.Request(
        'POST',
        Uri.parse(
          '${GoogleDriveConfig.driveUploadBase}/files?uploadType=resumable'
          '&supportsAllDrives=true'
          '&fields=id,name,mimeType,size,modifiedTime',
        ),
      )
        ..headers['Content-Type'] = 'application/json; charset=utf-8'
        ..headers['X-Upload-Content-Type'] = mimeType
        ..headers['X-Upload-Content-Length'] = '${bytes.length}'
        ..body = jsonEncode(metadata),
    );
    String? uploadUrl;
    for (final entry in sessionResponse.headers.entries) {
      if (entry.key.toLowerCase() == 'location') {
        uploadUrl = entry.value.trim();
        break;
      }
    }
    if (uploadUrl == null || uploadUrl.isEmpty) {
      throw const GoogleDriveException(
        'Google Drive did not return an upload session. Please try again.',
      );
    }
    final uploadResponse = await _sendWithRetry(
      (_) async => http.Request('PUT', Uri.parse(uploadUrl!))
        ..headers['Content-Type'] = mimeType
        ..bodyBytes = bytes,
    );
    final decoded = jsonDecode(uploadResponse.body);
    if (decoded is! Map) {
      throw const GoogleDriveException(
        'Google Drive uploaded the file but returned an invalid response.',
      );
    }
    return GoogleDriveFile.fromJson(Map<String, dynamic>.from(decoded));
  }

  GoogleDriveAccountInfo _accountInfo(GoogleSignInAccount account) =>
      GoogleDriveAccountInfo(
        email: account.email,
        displayName: account.displayName,
      );

  @override
  Future<GoogleDriveAccountInfo?> currentAccount() async {
    final cached = _account;
    if (cached != null) return _accountInfo(cached);
    try {
      await _ensureInitialized();
      final lightweight =
          GoogleSignIn.instance.attemptLightweightAuthentication();
      if (lightweight == null) return null;
      final account = await lightweight;
      if (account == null) return null;
      _account = account;
      return _accountInfo(account);
    } on GoogleSignInException catch (error) {
      debugPrint('Google Drive account lookup failed: $error');
      return null;
    } catch (error) {
      debugPrint('Google Drive account lookup failed: $error');
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    _account = null;
    try {
      await _ensureInitialized();
    } catch (error) {
      // If sign-in could not be initialized there is no cached session to
      // clear on this device; unlink itself should not fail because of that.
      debugPrint('Google Drive initialize failed during unlink: $error');
      return;
    }
    try {
      // Disconnect signs out and revokes the app authorization so the next
      // Drive action prompts for an account and consent again.
      await GoogleSignIn.instance.disconnect();
    } catch (error) {
      debugPrint(
        'Google Drive disconnect failed; falling back to sign out: $error',
      );
      try {
        await GoogleSignIn.instance.signOut();
      } catch (signOutError) {
        debugPrint('Google Drive sign out failed: $signOutError');
        throw const GoogleDriveException(
          'Could not unlink the Google Drive account. Check your connection and try again.',
        );
      }
    }
  }
}
