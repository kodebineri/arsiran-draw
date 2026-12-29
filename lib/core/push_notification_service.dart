import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

const MethodChannel _pushAvailabilityChannel = MethodChannel(
  'com.kodebineri.arsiran.draw/push',
);

/// FCM topic used for opt-in Arsiran Draw announcements (new brushes,
/// templates, and occasional updates). Send campaigns to this topic from the
/// Firebase Console or your backend.
const String arsiranPushUpdatesTopic = 'arsiran_updates';

/// Segment topic for customers with Arsiran Draw Pro active.
const String arsiranPushProTopic = 'arsiran_draw_pro';

/// Segment topic for customers who own at least
/// [arsiranPushPackCollectorMinPacks] add-on packs.
const String arsiranPushPackCollectorsTopic = 'arsiran_pack_collectors';
const int arsiranPushPackCollectorMinPacks = 3;

const String arsiranPushChannelId = 'arsiran_updates';
const String arsiranPushChannelName = 'Arsiran Draw announcements';
const String arsiranPushChannelDescription =
    'New brushes, templates, features, and occasional Arsiran Draw updates.';

/// Must be a top-level function for background isolates.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (error) {
    debugPrint('Push background handler failed: $error');
  }
}

/// Registers the FCM background isolate handler before `runApp`.
void registerFirebaseMessagingBackgroundHandler() {
  if (!isPushNotificationPlatformSupported()) return;
  try {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (error) {
    debugPrint('Could not register push background handler: $error');
  }
}

bool isPushNotificationPlatformSupported() {
  if (kIsWeb) return false;
  if (Platform.environment['FLUTTER_TEST'] == 'true') return false;
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}

/// Injectable push notification transport. Real builds use Firebase Cloud
/// Messaging; widget tests and desktop use [UnavailablePushNotificationService].
abstract class PushNotificationService {
  bool get isAvailable;

  /// Checks platform/device support (on Android this verifies that Google Play
  /// services is installed and enabled, since FCM requires it).
  Future<bool> detectAvailability();

  /// Initialises Firebase/notification plugins. Safe to call repeatedly and
  /// returns false when push is unavailable or not configured.
  Future<bool> initialize();

  /// Requests OS notification permission and reports whether it was granted.
  Future<bool> requestPermission();

  Future<void> subscribeToTopic(String topic);

  Future<void> unsubscribeFromTopic(String topic);

  void dispose();
}

class UnavailablePushNotificationService implements PushNotificationService {
  const UnavailablePushNotificationService();

  @override
  bool get isAvailable => false;

  @override
  Future<bool> detectAvailability() async => false;

  @override
  Future<bool> initialize() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> subscribeToTopic(String topic) async {}

  @override
  Future<void> unsubscribeFromTopic(String topic) async {}

  @override
  void dispose() {}
}

PushNotificationService createDefaultPushNotificationService() {
  if (!isPushNotificationPlatformSupported()) {
    return const UnavailablePushNotificationService();
  }
  return FirebasePushNotificationService();
}

class FirebasePushNotificationService implements PushNotificationService {
  bool _available = false;
  bool? _detectedAvailability;
  bool _ready = false;
  Future<bool>? _initFuture;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  FlutterLocalNotificationsPlugin? _localNotifications;
  int _notificationId = 1000;

  @override
  bool get isAvailable => _available;

  @override
  Future<bool> detectAvailability() async {
    final cached = _detectedAvailability;
    if (cached != null) return cached;
    var supported = isPushNotificationPlatformSupported();
    bool? hasPlayServices;
    if (supported && defaultTargetPlatform == TargetPlatform.android) {
      try {
        hasPlayServices = await _pushAvailabilityChannel.invokeMethod<bool>(
          'isGooglePlayServicesAvailable',
        );
        supported = hasPlayServices == true;
      } catch (error) {
        debugPrint('Google Play services availability check failed: $error');
        // Missing/older native channel or check failure: hide the option
        // instead of showing a toggle that will time out on topic registration.
        supported = false;
      }
    }
    debugPrint(
      'Push notifications availability: $supported'
      '${defaultTargetPlatform == TargetPlatform.android ? ' '
                '(Google Play services: ${hasPlayServices ?? false})' : ''}',
    );
    _available = supported;
    _detectedAvailability = supported;
    return supported;
  }

  @override
  Future<bool> initialize() {
    if (!isAvailable) return Future<bool>.value(false);
    if (_ready) return Future<bool>.value(true);
    return _initFuture ??= _initializeInternal();
  }

  Future<bool> _initializeInternal() async {
    if (!await detectAvailability()) return false;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      if (Platform.isAndroid) {
        await _initializeLocalNotifications();
      }
      if (Platform.isIOS) {
        // Let iOS present notification banners while the app is foregrounded.
        await FirebaseMessaging.instance
            .setForegroundNotificationPresentationOptions(
              alert: true,
              badge: true,
              sound: true,
            );
      }
      await _foregroundSubscription?.cancel();
      _foregroundSubscription = FirebaseMessaging.onMessage.listen(
        _handleForegroundMessage,
      );
      _ready = true;
      return true;
    } catch (error) {
      debugPrint('Push notification initialization failed: $error');
      _ready = false;
      _initFuture = null;
      return false;
    }
  }

  Future<void> _initializeLocalNotifications() async {
    final plugin = FlutterLocalNotificationsPlugin();
    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_notify'),
    );
    await plugin.initialize(settings: initializationSettings);
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        arsiranPushChannelId,
        arsiranPushChannelName,
        description: arsiranPushChannelDescription,
        importance: Importance.high,
      ),
    );
    _localNotifications = plugin;
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final notification = message.notification;
    final title =
        notification?.title ?? message.data['title']?.toString() ?? '';
    final body = notification?.body ?? message.data['body']?.toString() ?? '';
    if (title.trim().isEmpty && body.trim().isEmpty) return;
    // iOS displays foreground notifications natively via
    // setForegroundNotificationPresentationOptions; Android does not.
    if (!Platform.isAndroid) return;
    final plugin = _localNotifications;
    if (plugin == null) return;
    try {
      _notificationId = _notificationId >= 0x7ffffffe
          ? 1000
          : _notificationId + 1;
      await plugin.show(
        id: _notificationId,
        title: title.trim().isEmpty ? 'Arsiran Draw' : title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            arsiranPushChannelId,
            arsiranPushChannelName,
            channelDescription: arsiranPushChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_stat_notify',
          ),
        ),
      );
    } catch (error) {
      debugPrint('Could not display foreground notification: $error');
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!await initialize()) return false;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final status = settings.authorizationStatus;
      return status == AuthorizationStatus.authorized ||
          status == AuthorizationStatus.provisional;
    } catch (error) {
      debugPrint('Push notification permission request failed: $error');
      return false;
    }
  }

  @override
  Future<void> subscribeToTopic(String topic) async {
    if (!await initialize()) {
      throw StateError('Push notifications are not available.');
    }
    await FirebaseMessaging.instance
        .subscribeToTopic(topic)
        .timeout(const Duration(seconds: 20));
  }

  @override
  Future<void> unsubscribeFromTopic(String topic) async {
    if (!isAvailable) return;
    try {
      if (Firebase.apps.isEmpty && !await initialize()) return;
      await FirebaseMessaging.instance
          .unsubscribeFromTopic(topic)
          .timeout(const Duration(seconds: 20));
    } catch (error) {
      debugPrint('Push topic unsubscribe failed: $error');
    }
  }

  @override
  void dispose() {
    final subscription = _foregroundSubscription;
    _foregroundSubscription = null;
    subscription?.cancel();
  }
}
