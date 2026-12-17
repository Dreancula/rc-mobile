import 'dart:math';
import 'package:flutter/material.dart';
import '../database/hive_db.dart';
import '../models/notification_model.dart';
import 'sound_helper.dart';

class NotificationService extends ChangeNotifier {
  NotificationService._();
  static final NotificationService _instance = NotificationService._();
  factory NotificationService() => _instance;

  final HiveDb _db = HiveDb.instance;
  int _unreadCount = 0;
  int _unreadUserCount = 0;
  int _unreadAdminCount = 0;

  int get unreadCount => _unreadCount;
  int get unreadUserCount => _unreadUserCount;
  int get unreadAdminCount => _unreadAdminCount;

  bool _initialized = false;

  void initialize() {
    // Always refresh counts so a new session doesn't inherit stale values.
    _refreshUnreadCount();
    if (_initialized) {
      notifyListeners();
      return;
    }
    _initialized = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });
  }

  /// Reset in-memory state (call on logout).
  void reset() {
    _unreadCount = 0;
    _unreadUserCount = 0;
    _unreadAdminCount = 0;
    notifyListeners();
  }

  Future<void> createNotification({
    required String title,
    required String body,
    required NotificationType type,
    String? orderId,
    required String recipient,
  }) async {
    final notif = NotificationModel(
      id: 'notif_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}',
      title: title,
      body: body,
      type: type,
      orderId: orderId,
      createdAt: DateTime.now(),
      recipient: recipient,
    );

    await _db.saveNotification(notif);
    _refreshUnreadCount();
    notifyListeners();
    _playSound();
  }

  void _refreshUnreadCount() {
    final session = _db.getUserSession();
    final email = session?['email']?.toString();
    final userId = session?['id']?.toString();
    _unreadCount = _db.getUnreadNotificationCount();
    _unreadUserCount = _db.getUnreadNotificationCountForUser(
      email: email,
      userId: userId,
    );
    _unreadAdminCount = _db.getUnreadNotificationCount(recipient: 'admin');
  }

  Future<void> refresh() async {
    _refreshUnreadCount();
    notifyListeners();
  }

  Future<void> markAsRead(String id) async {
    await _db.markNotificationAsRead(id);
    _refreshUnreadCount();
    notifyListeners();
  }

  Future<void> markAllAsRead({String? recipient, String? email, String? userId}) async {
    await _db.markAllNotificationsAsRead(
      recipient: recipient,
      email: email,
      userId: userId,
    );
    _refreshUnreadCount();
    notifyListeners();
  }

  Future<void> deleteNotification(String id) async {
    await _db.deleteNotification(id);
    _refreshUnreadCount();
    notifyListeners();
  }

  void _playSound() {
    SoundHelper.playNotificationSound();
  }

  List<NotificationModel> getNotifications({
    String? recipient,
    String? email,
    String? userId,
  }) {
    var list = _db.getNotifications();
    if (recipient != null) {
      if (recipient == 'admin') {
        list = list
            .where((n) => n.recipient == 'admin' || n.recipient == 'both')
            .toList();
      } else if (recipient == 'user') {
        // User-facing notifications: prefer user-specific recipient.
        // Legacy 'user'/'both' are included for backward compat but will be
        // cleared on logout; new notifications should target email/userId.
        list = list.where((n) {
          final r = n.recipient;
          if (r == 'both' || r == 'user') return true;
          if (email != null && email.isNotEmpty && r == email) return true;
          if (userId != null && userId.isNotEmpty && r == userId) return true;
          return false;
        }).toList();
      } else {
        // Treat as explicit recipient id/email.
        list = list.where((n) => n.recipient == recipient || n.recipient == 'both').toList();
      }
    }
    return list;
  }
}
