import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

enum AccessCodeStatus { valid, invalid, unavailable, error }

class AccessCodeResult {
  const AccessCodeResult(this.status, [this.message]);

  const AccessCodeResult.valid() : this(AccessCodeStatus.valid);
  const AccessCodeResult.invalid([String? message])
      : this(AccessCodeStatus.invalid, message);
  const AccessCodeResult.unavailable([String? message])
      : this(AccessCodeStatus.unavailable, message);
  const AccessCodeResult.error([String? message])
      : this(AccessCodeStatus.error, message);

  final AccessCodeStatus status;
  final String? message;

  bool get isValid => status == AccessCodeStatus.valid;

  String get displayMessage => message ?? 'Invalid access code.';
}

/// Injectable verifier for local/access unlock codes stored in Firestore.
abstract class AccessCodeService {
  bool get isAvailable;

  Future<AccessCodeResult> verifyCode(String code);
}

class UnavailableAccessCodeService implements AccessCodeService {
  const UnavailableAccessCodeService();

  @override
  bool get isAvailable => false;

  @override
  Future<AccessCodeResult> verifyCode(String code) async =>
      const AccessCodeResult.unavailable(
        'Access code verification is not available in this build.',
      );
}

bool isAccessCodePlatformSupported() {
  if (kIsWeb) return false;
  if (Platform.environment['FLUTTER_TEST'] == 'true') return false;
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}

AccessCodeService createDefaultAccessCodeService() {
  if (!isAccessCodePlatformSupported()) {
    return const UnavailableAccessCodeService();
  }
  return FirestoreAccessCodeService();
}

/// Verifies access codes against the Firestore `user_access` collection:
/// documents have `code` (string) and `is_active` (boolean).
const MethodChannel _accessChannel = MethodChannel(
  'com.kodebineri.arsiran.draw/access',
);

class FirestoreAccessCodeService implements AccessCodeService {
  bool _initialized = false;

  @override
  bool get isAvailable => isAccessCodePlatformSupported();

  Future<void> _ensureFirebase() async {
    if (_initialized) return;
    if (Firebase.apps.isEmpty) {
      try {
        await Firebase.initializeApp();
      } catch (error) {
        debugPrint('Firebase initialize failed: $error');
        rethrow;
      }
    }
    _initialized = true;
  }

  List<String> _codeCandidates(String raw) {
    final base = raw.trim().replaceAll(RegExp(r'[\u200B-\u200D\uFEFF]'), '');
    if (base.isEmpty) return const [];
    final noSpaces = base.replaceAll(RegExp(r'\s+'), '');
    return <String>{
      base,
      base.toUpperCase(),
      base.toLowerCase(),
      noSpaces,
      noSpaces.toUpperCase(),
    }.where((value) => value.isNotEmpty).toList(growable: false);
  }

  /// HTTPS fallback for Android devices where the Firestore gRPC client
  /// reports `unavailable`. Uses the Firebase Android API key plus the
  /// installed app's package/signing certificate headers (required by the
  /// Android-restricted API key), matching the Dart/Flutter Firestore REST
  /// structured query.
  Future<AccessCodeResult?> _verifyViaRest(List<String> candidates) async {
    if (!Platform.isAndroid) return null;
    final FirebaseOptions options;
    try {
      options = Firebase.app().options;
    } catch (_) {
      return null;
    }
    final projectId = options.projectId.trim();
    final apiKey = options.apiKey.trim();
    if (projectId.isEmpty || apiKey.isEmpty) return null;

    String packageName = 'com.kodebineri.arsiran.draw';
    List<String> sha1s = const [];
    try {
      final info =
          await _accessChannel.invokeMapMethod<String, dynamic>(
            'getSigningInfo',
          ) ??
          const <String, dynamic>{};
      final resolvedPackage = info['packageName'];
      if (resolvedPackage is String && resolvedPackage.isNotEmpty) {
        packageName = resolvedPackage;
      }
      final rawHashes = info['sha1s'];
      if (rawHashes is List) {
        sha1s = rawHashes
            .whereType<String>()
            .map((value) => value.trim().toUpperCase())
            .where((value) => value.isNotEmpty)
            .toList(growable: false);
      }
    } catch (error) {
      debugPrint('Access code signing info lookup failed: $error');
    }
    if (sha1s.isEmpty) return null;

    final uri = Uri.parse(
      'https://firestore.googleapis.com/v1/projects/$projectId'
      '/databases/(default)/documents:runQuery?key=$apiKey',
    );
    var foundInactive = false;
    var restDenied = false;
    for (final candidate in candidates) {
      final body = jsonEncode({
        'structuredQuery': {
          'from': [
            {'collectionId': 'user_access'},
          ],
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': 'code'},
              'op': 'EQUAL',
              'value': {'stringValue': candidate},
            },
          },
          'limit': 1,
        },
      });
      for (final sha1 in sha1s) {
        try {
          final response = await http
              .post(
                uri,
                headers: {
                  'Content-Type': 'application/json',
                  'X-Android-Package': packageName,
                  'X-Android-Cert': sha1,
                },
                body: body,
              )
              .timeout(const Duration(seconds: 15));
          if (response.statusCode == 200) {
            final decoded = jsonDecode(response.body);
            if (decoded is! List) continue;
            final docs = decoded
                .whereType<Map>()
                .where((entry) => entry['document'] is Map)
                .toList();
            if (docs.isEmpty) continue;
            final document = docs.first['document'] as Map;
            final fields = document['fields'];
            final isActive = fields is Map &&
                fields['is_active'] is Map &&
                (fields['is_active'] as Map)['booleanValue'] == true;
            if (isActive) return const AccessCodeResult.valid();
            foundInactive = true;
          } else if (response.statusCode == 403) {
            restDenied = true;
            debugPrint(
              'Access code REST request denied (${response.statusCode}) for '
              'sha1 $sha1',
            );
            continue;
          } else {
            debugPrint(
              'Access code REST request failed (${response.statusCode}): '
              '${response.body}',
            );
            return AccessCodeResult.error(
              'Could not verify the access code (rest-${response.statusCode}). '
              'Check your connection and try again.',
            );
          }
        } on TimeoutException {
          return const AccessCodeResult.error(
            'Could not verify the access code (rest-timeout). '
            'Check your connection and try again.',
          );
        } catch (error) {
          debugPrint('Access code REST request failed: $error');
          return const AccessCodeResult.error(
            'Could not verify the access code (rest-connection). '
            'Check your connection and try again.',
          );
        }
      }
    }
    if (foundInactive) {
      return const AccessCodeResult.invalid(
        'This access code is not active.',
      );
    }
    if (restDenied) {
      return const AccessCodeResult.error(
        'Could not verify the access code (rest-403). '
        'Check your connection and try again.',
      );
    }
    debugPrint('Access code not found (REST). Candidates tried: $candidates');
    return const AccessCodeResult.invalid('Invalid access code.');
  }

  @override
  Future<AccessCodeResult> verifyCode(String rawCode) async {
    final candidates = _codeCandidates(rawCode);
    if (candidates.isEmpty) {
      return const AccessCodeResult.invalid('Enter an access code.');
    }
    try {
      await _ensureFirebase();
    } catch (error) {
      debugPrint('Access code verification is not configured: $error');
      return const AccessCodeResult.unavailable(
        'Access code verification is not configured in this build.',
      );
    }
    try {
      final restResult = await _verifyViaRest(candidates);
      if (restResult != null) return restResult;
      var foundInactive = false;
      for (final candidate in candidates) {
        final snapshot = await FirebaseFirestore.instance
            .collection('user_access')
            .where('code', isEqualTo: candidate)
            .limit(1)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 15));
        if (snapshot.docs.isEmpty) continue;
        if (snapshot.docs.first.data()['is_active'] == true) {
          return const AccessCodeResult.valid();
        }
        foundInactive = true;
      }
      if (foundInactive) {
        return const AccessCodeResult.invalid(
          'This access code is not active.',
        );
      }
      debugPrint('Access code not found. Candidates tried: $candidates');
      return const AccessCodeResult.invalid('Invalid access code.');
    } on FirebaseException catch (error) {
      debugPrint(
        'Access code Firestore verification failed: ${error.code} ${error.message}',
      );
      if (error.code == 'permission-denied') {
        return const AccessCodeResult.error(
          'Access code verification is temporarily unavailable (permission-denied). Please try again later.',
        );
      }
      return AccessCodeResult.error(
        'Could not verify the access code (${error.code}). Check your connection and try again.',
      );
    } on TimeoutException {
      return const AccessCodeResult.error(
        'Could not verify the access code (timeout). Check your connection and try again.',
      );
    } catch (error) {
      debugPrint('Access code verification failed: $error');
      return const AccessCodeResult.error(
        'Could not verify the access code (verification error). Check your connection and try again.',
      );
    }
  }
}
