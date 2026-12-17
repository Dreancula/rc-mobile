import 'dart:math';
import 'package:flutter/material.dart';
import '../database/hive_db.dart';
import '../models/notification_model.dart';
import 'local_notification_service.dart';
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
    // Mark existing notifications as seen so we don't spam on first launch.
    final existing = _db.getNotifications();
    LocalNotificationService.instance.markSeen(existing.map((e) => e.id));
    // Also mark existing chat messages as seen to avoid spamming old unread chats.
    try {
      for (final raw in _db.messagesBox.values) {
        if (raw is! Map) continue;
        final id = (raw['id'] ?? '').toString();
        if (id.isNotEmpty) LocalNotificationService.instance.markSeen(['chat_$id']);
      }
    } catch (_) {}
    LocalNotificationService.instance.init();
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

    // Only show system notification if it's for the current logged-in user/role.
    final session = _db.getUserSession();
    final email = session?['email']?.toString();
    final userId = session?['id']?.toString();
    final role = session?['role']?.toString() ?? 'user';
    final r = notif.recipient;
    final isForCurrent = role == 'admin'
        ? (r == 'admin' || r == 'both')
        : (r == 'both' || r == 'user' || (email != null && r == email) || (userId != null && r == userId));
    if (isForCurrent) {
      await LocalNotificationService.instance.show(
        id: notif.id,
        title: notif.title,
        body: notif.body,
        payload: _payloadForNotification(notif, role: role),
      );
    }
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
    await _showNewUnreadSystemNotifications();
    await _showNewChatSystemNotifications();
    notifyListeners();
  }

  /// Show system notifications for new incoming chat messages.
  Future<void> _showNewChatSystemNotifications() async {
    final session = _db.getUserSession();
    final email = session?['email']?.toString() ?? '';
    final role = session?['role']?.toString() ?? 'user';
    if (email.isEmpty && role != 'admin') return;

    try {
      for (final raw in _db.messagesBox.values) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final senderRole = (map['senderRole'] ?? '').toString();
        final senderEmail = (map['senderEmail'] ?? '').toString();
        final receiverEmail = (map['receiverEmail'] ?? '').toString();
        final message = (map['message'] ?? '').toString();
        final id = (map['id'] ?? '').toString();
        final isRead = map['isRead'] == true;
        if (id.isEmpty || isRead) continue;

        final isIncoming = role == 'admin'
            ? (senderRole == 'user') // admin receives user messages
            : (senderRole == 'admin' && (receiverEmail == email || receiverEmail == ''));
        if (!isIncoming) continue;
        if (senderEmail == email) continue;

        await LocalNotificationService.instance.show(
          id: 'chat_$id',
          title: role == 'admin' ? 'Pesan baru dari $senderEmail' : 'Pesan baru dari Admin',
          body: message.isEmpty ? 'Anda menerima pesan baru' : message,
          payload: {
            'route': 'chat',
            'recipient': role,
            'email': senderEmail,
          },
        );
      }
    } catch (_) {}
  }

  /// Show system notifications for newly-synced unread notifications.
  Future<void> _showNewUnreadSystemNotifications() async {
    final session = _db.getUserSession();
    final email = session?['email']?.toString();
    final userId = session?['id']?.toString();
    final role = session?['role']?.toString() ?? 'user';

    final all = _db.getNotifications();
    final relevant = all.where((n) {
      final r = n.recipient;
      if (role == 'admin') return r == 'admin' || r == 'both';
      if (r == 'both' || r == 'user') return true; // legacy
      if (email != null && email.isNotEmpty && r == email) return true;
      if (userId != null && userId.isNotEmpty && r == userId) return true;
      return false;
    }).where((n) => !n.isRead);

    for (final n in relevant.take(10)) {
      await LocalNotificationService.instance.show(
        id: n.id,
        title: n.title,
        body: n.body,
        payload: _payloadForNotification(n, role: role),
      );
    }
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

  Map<String, dynamic> _payloadForNotification(NotificationModel notif, {required String role}) {
    // Most notifications are order-related.
    if (notif.orderId != null && notif.orderId!.isNotEmpty) {
      return {
        'route': 'order',
        'orderId': notif.orderId,
        'recipient': role,
      };
    }
    return {
      'route': 'notifications',
      'recipient': role,
    };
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
