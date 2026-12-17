import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

typedef LocalNotificationTapCallback = void Function(Map<String, dynamic> payload);

class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  final Set<String> _shownIds = <String>{};
  LocalNotificationTapCallback? onTap;
  Map<String, dynamic>? _pendingTapPayload;

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'rc_order_updates_v2',
    'Order & App Updates',
    description: 'Notifikasi pesanan, chat, dan update aplikasi',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
    showBadge: true,
  );

  Future<void> init() async {
    if (_initialized) return;
    if (kIsWeb) {
      _initialized = true;
      return;
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    final initSettings = InitializationSettings(
      android: androidInit,
      iOS: iosInit,
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) {
        final payload = _decodePayload(response.payload);
        if (payload == null) return;
        if (onTap != null) {
          onTap!(payload);
        } else {
          _pendingTapPayload = payload;
        }
      },
    );

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_channel);
    await androidPlugin?.requestNotificationsPermission();

    final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    await iosPlugin?.requestPermissions(alert: true, badge: true, sound: true);

    // Handle case where app was launched by tapping a notification.
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      final payload = _decodePayload(launchDetails!.notificationResponse?.payload);
      if (payload != null) {
        _pendingTapPayload = payload;
      }
    }

    _initialized = true;
    debugPrint('✅ LocalNotificationService initialized');
  }

  void setTapHandler(LocalNotificationTapCallback handler) {
    onTap = handler;
    final pending = _pendingTapPayload;
    if (pending != null) {
      _pendingTapPayload = null;
      handler(pending);
    }
  }

  Future<void> show({
    required String id,
    required String title,
    required String body,
    Map<String, dynamic>? payload,
  }) async {
    if (!_initialized) {
      await init();
    }
    if (kIsWeb) return;
    if (_shownIds.contains(id)) return;
    _shownIds.add(id);

    // Keep set bounded.
    if (_shownIds.length > 500) {
      _shownIds.remove(_shownIds.first);
    }

    final notifId = id.hashCode & 0x7fffffff;
    const androidDetails = AndroidNotificationDetails(
      'rc_order_updates_v2',
      'Order & App Updates',
      channelDescription: 'Notifikasi pesanan, chat, dan update aplikasi',
      importance: Importance.max,
      priority: Priority.max,
      icon: '@mipmap/ic_launcher',
      playSound: true,
      enableVibration: true,
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.message,
      ticker: 'RC Mobile',
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(android: androidDetails, iOS: iosDetails);

    try {
      await _plugin.show(
        notifId,
        title,
        body,
        details,
        payload: payload == null ? null : jsonEncode(payload),
      );
    } catch (e) {
      debugPrint('⚠️ Failed to show local notification: $e');
    }
  }

  /// Mark IDs as already seen (prevents spamming old notifications on first launch).
  void markSeen(Iterable<String> ids) {
    _shownIds.addAll(ids);
  }

  Map<String, dynamic>? _decodePayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }
}
