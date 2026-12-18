import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/models/notification_model.dart';
import '../../../../core/database/hive_db.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../home/presentation/screens/history_screen.dart';
import '../../../admin/presentation/screens/admin_screen.dart';

class NotificationScreen extends StatelessWidget {
  final String? recipient;
  const NotificationScreen({super.key, this.recipient});

  @override
  Widget build(BuildContext context) {
    final service = NotificationService();
    service.initialize();
    final session = HiveDb.instance.getUserSession();
    final email = session?['email']?.toString();
    final userId = session?['id']?.toString();

    return Consumer<NotificationService>(
      builder: (context, notifService, _) {
        final notifications = notifService.getNotifications(
          recipient: recipient,
          email: email,
          userId: userId,
        );
        final unreadCount = notifications.where((n) => !n.isRead).length;

        return Scaffold(
          backgroundColor: AppColors.offWhite,
          appBar: AppBar(
            backgroundColor: AppColors.pureWhite,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, size: 18),
              color: AppColors.pitchBlack,
              onPressed: () => Navigator.pop(context),
            ),
            title: const Text(
              'Notifikasi',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.pitchBlack,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Sinkronkan Notifikasi',
                icon: const Icon(Icons.refresh_rounded, color: AppColors.pitchBlack, size: 20),
                onPressed: () async {
                  // Sync based on actual identity for users, role for admin.
                  final target = (recipient == 'admin') ? 'admin' : (email ?? recipient);
                  final remote = await SupabaseService.getNotifications(recipient: target);
                  for (final n in remote) {
                    await HiveDb.instance.notificationsBox.put(n.id, n.toMap());
                  }
                  // Also fetch legacy role-based user notifications for backward compat.
                  if (recipient != 'admin') {
                    final legacy = await SupabaseService.getNotifications(recipient: 'user');
                    for (final n in legacy) {
                      await HiveDb.instance.notificationsBox.put(n.id, n.toMap());
                    }
                  }
                  await notifService.refresh();
                },
              ),
              if (unreadCount > 0)
                TextButton(
                  onPressed: () => notifService.markAllAsRead(
                    recipient: recipient,
                    email: email,
                    userId: userId,
                  ),
                  child: const Text(
                    'Tandai Dibaca',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.pitchBlack,
                    ),
                  ),
                ),
            ],
          ),
          body: notifications.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            color: AppColors.lightGrey,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Icon(
                            Icons.notifications_none_rounded,
                            size: 42,
                            color: AppColors.softGrey.withValues(alpha: 0.8),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Belum ada notifikasi',
                          style: AppTextStyles.heading4.copyWith(
                            color: AppColors.pitchBlack,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Update pesanan, chat, dan info penting akan muncul di sini.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.softGrey,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: notifications.length + 1,
                  separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 10 : 8),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.pureWhite,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.borderGrey),
                            ),
                            child: Text(
                              unreadCount > 0 ? '$unreadCount belum dibaca' : 'Semua sudah dibaca',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: unreadCount > 0 ? AppColors.pitchBlack : AppColors.softGrey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    final notif = notifications[index - 1];
                    return _buildNotificationCard(context, notif, notifService);
                  },
                ),
        );
      },
    );
  }

  Widget _buildNotificationCard(
    BuildContext context,
    NotificationModel notif,
    NotificationService service,
  ) {
    final iconData = _iconForType(notif.type);
    final iconColor = _colorForType(notif.type);

    final canOpenOrder = notif.orderId != null && notif.orderId!.isNotEmpty;
    return GestureDetector(
      onTap: () {
        if (!notif.isRead) service.markAsRead(notif.id);
        _handleTap(context, notif);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(AppConstants.spacingM),
        decoration: BoxDecoration(
          color: notif.isRead ? AppColors.pureWhite : const Color(0xFFF7F7F7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: notif.isRead
                ? AppColors.borderGrey
                : AppColors.pitchBlack.withValues(alpha: 0.08),
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadowColor.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(iconData, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          notif.title,
                          style: AppTextStyles.labelLarge.copyWith(
                            fontWeight:
                                notif.isRead ? FontWeight.w600 : FontWeight.w700,
                            color: AppColors.pitchBlack,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (!notif.isRead)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(top: 4),
                          decoration: const BoxDecoration(
                            color: AppColors.error,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notif.body,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.darkGrey,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        _formatTime(notif.createdAt),
                        style: AppTextStyles.bodyXSmall.copyWith(
                          color: AppColors.softGrey,
                        ),
                      ),
                      const Spacer(),
                      if (canOpenOrder)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Lihat pesanan',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: AppColors.pitchBlack,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.pitchBlack),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconForType(NotificationType type) {
    switch (type) {
      case NotificationType.newOrder:
        return Icons.shopping_bag_rounded;
      case NotificationType.paymentConfirmed:
        return Icons.payment_rounded;
      case NotificationType.orderProcessing:
        return Icons.inventory_2_rounded;
      case NotificationType.orderShipped:
        return Icons.local_shipping_rounded;
      case NotificationType.orderDelivered:
        return Icons.check_circle_rounded;
      case NotificationType.orderCancelled:
        return Icons.cancel_rounded;
      case NotificationType.referralReward:
        return Icons.card_giftcard_rounded;
    }
  }

  Color _colorForType(NotificationType type) {
    switch (type) {
      case NotificationType.newOrder:
        return AppColors.info;
      case NotificationType.paymentConfirmed:
        return AppColors.success;
      case NotificationType.orderProcessing:
        return AppColors.charcoal;
      case NotificationType.orderShipped:
        return AppColors.warning;
      case NotificationType.orderDelivered:
        return AppColors.success;
      case NotificationType.orderCancelled:
        return AppColors.error;
      case NotificationType.referralReward:
        return const Color(0xFF7C3AED);
    }
  }

  void _handleTap(BuildContext context, NotificationModel notif) {
    final session = HiveDb.instance.getUserSession();
    final role = session?['role']?.toString() ?? 'user';
    final isAdmin = role == 'admin' || recipient == 'admin';

    // Order-related notifications -> open orders/history screen.
    if (notif.orderId != null && notif.orderId!.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => isAdmin
              ? const AdminScreen(initialIndex: 3)
              : const HistoryScreen(),
        ),
      );
      return;
    }

    // Fallback: for now no dedicated chat notification type, but keep useful default.
    // If opened from admin notification center and it's not order-related, do nothing special.
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}
