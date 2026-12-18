import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../../core/database/hive_db.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/product_image.dart';
import '../../../../core/localization/translations.dart';
import '../../data/repositories/order_repository.dart';
import '../../domain/models/order_model.dart';
import 'package:rc_mobile_v2/features/admin/data/services/pdf_generator.dart';
import 'chat_screen.dart';
import 'complaint_screen.dart';
import 'review_screen.dart';
import 'qr_scanner_screen.dart';
import '../../../../core/services/qr_decoder_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with SingleTickerProviderStateMixin {
  final OrderRepository _orderRepo = OrderRepository();
  final HiveDb _db = HiveDb.instance;
  late TabController _tabController;
  Timer? _autoRefreshTimer;

  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() => _selectedIndex = _tabController.index);
      }
    });
    _refreshOrders();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _refreshOrders(silent: true);
    });
  }

  Future<void> _refreshOrders({bool silent = false}) async {
    try {
      await SupabaseService.syncOrdersFromRemote();
      _orderRepo.reload();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  List<_TabItem> _getTabs() {
    return [
      _TabItem(label: Translations.of('all', context), status: null),
      _TabItem(label: Translations.of('status_processing', context), status: 'processing'),
      _TabItem(label: Translations.of('status_shipped', context), status: 'shipped'),
      _TabItem(label: Translations.of('status_delivered', context), status: 'delivered'),
    ];
  }

  List<OrderModel> _getFilteredOrders() {
    final session = _db.getUserSession();
    final userId = session?['id'] ?? '';
    final orders = _orderRepo.getUserOrders(userId);
    final tabs = _getTabs();
    final status = tabs[_selectedIndex].status;
    if (status == null) return orders.where((o) => o.items.isNotEmpty).toList();
    if (status == 'processing') {
      return orders
          .where(
            (o) =>
                (o.status == OrderStatus.paid ||
                    o.status == OrderStatus.processing) &&
                o.items.isNotEmpty,
          )
          .toList();
    }
    final targetStatus = _statusFromString(status);
    return orders
        .where((o) => o.status == targetStatus && o.items.isNotEmpty)
        .toList();
  }

  OrderStatus _statusFromString(String s) {
    switch (s) {
      case 'paid':
        return OrderStatus.paid;
      case 'processing':
        return OrderStatus.processing;
      case 'shipped':
        return OrderStatus.shipped;
      case 'delivered':
        return OrderStatus.delivered;
      default:
        return OrderStatus.pending;
    }
  }

  void _confirmReceived(OrderModel order) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _OrderVerificationSheet(
        order: order,
        onVerified: () => setState(() {}),
      ),
    );
  }

  void _openComplaint(OrderModel order) {
    if (!order.isVerified) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.info_outline, color: AppColors.error),
              SizedBox(width: 8),
              Text('Garansi Tidak Berlaku', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ],
          ),
          content: const Text(
            'Pesanan ini diselesaikan tanpa verifikasi kode paket kemasan. Sesuai ketentuan, Anda tidak dapat mengajukan komplain atau retur barang. Anda hanya dapat memberikan ulasan produk.',
            style: TextStyle(fontSize: 14, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup', style: TextStyle(color: AppColors.pitchBlack, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
      return;
    }

    if (!order.isWarrantyActive) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.timer_off_outlined, color: AppColors.softGrey),
              SizedBox(width: 8),
              Text('Garansi Telah Berakhir', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ],
          ),
          content: const Text(
            'Masa garansi 7 hari untuk pesanan ini telah berakhir. Batas waktu pengajuan komplain atau retur sudah ditutup.',
            style: TextStyle(fontSize: 14, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup', style: TextStyle(color: AppColors.pitchBlack, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
      return;
    }

    final user = _db.getUserSession();
    if (user == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ComplaintScreen(
          orderId: order.id,
          orderNumber: order.orderNumber,
          orderTotal: order.totalPrice,
        ),
      ),
    ).then((_) => setState(() {}));
  }

  void _openReview(OrderModel order) {
    final user = _db.getUserSession();
    if (user == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ReviewScreen(order: order)),
    ).then((_) => setState(() {}));
  }

  Widget _buildReviewButton(OrderModel order) {
    final user = _db.getUserSession();
    final email = user?['email'] as String? ?? '';
    final hasReviewed = _db.hasUserReviewedOrder(order.id, email);

    if (hasReviewed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, size: 16, color: AppColors.success),
            const SizedBox(width: 6),
            Text(
              Translations.of('already_reviewed', context),
              style: AppTextStyles.labelMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.success,
              ),
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: () => _openReview(order),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.pitchBlack.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppColors.pitchBlack.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.star_border_rounded,
              size: 16,
              color: AppColors.pitchBlack,
            ),
            const SizedBox(width: 6),
            Text(
              Translations.of('give_review', context),
              style: AppTextStyles.labelMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.pitchBlack,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stats = _orderRepo.getOrderStats();
    return Container(
      color: AppColors.pureWhite,
      child: SafeArea(
        child: Scaffold(
      backgroundColor: AppColors.offWhite,
      appBar: _buildAppBar(stats),
      body: Column(
        children: [
          _buildTabBar(),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.pitchBlack,
              onRefresh: _refreshOrders,
              child: _buildOrdersList(),
            ),
          ),
        ],
      ),
        ),
      ),
    );
  }

  // ============================================================
  // APP BAR (HEADER STYLE KAYAK KATEGORI)
  // ============================================================
  PreferredSizeWidget _buildAppBar(Map<String, int> stats) {
    return AppBar(
      backgroundColor: AppColors.pureWhite,
      elevation: 0,
      primary: false,
      title: Row(
        children: [
          Container(
            width: 4,
            height: 24,
            decoration: BoxDecoration(
              gradient: AppColors.blackGradient,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            Translations.of('my_orders_title', context),
            style: AppTextStyles.heading3.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ChatScreen()),
            ),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.chat_outlined,
                color: AppColors.pitchBlack,
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.pitchBlack,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.receipt_long,
                  color: AppColors.pureWhite,
                  size: 12,
                ),
                const SizedBox(width: 4),
                Text(
                  '${stats['total'] ?? 0}',
                  style: AppTextStyles.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.pureWhite,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      centerTitle: false,
    );
  }

  // ============================================================
  // TAB BAR
  // ============================================================
  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.lightGrey.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 40,
          child: TabBar(
            controller: _tabController,
            isScrollable: false,
            indicator: BoxDecoration(
              color: AppColors.pitchBlack,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: AppColors.pitchBlack.withValues(alpha: 0.12),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            indicatorPadding: const EdgeInsets.all(4),
            dividerColor: Colors.transparent,
            labelColor: AppColors.pureWhite,
            unselectedLabelColor: AppColors.softGrey,
            labelStyle: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
            unselectedLabelStyle: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w500),
            tabs: _getTabs().map((tab) => Tab(text: tab.label)).toList(),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // ORDERS LIST
  // ============================================================
  Widget _buildOrdersList() {
    final orders = _getFilteredOrders();
    if (orders.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.lightGrey.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.receipt_long_outlined,
                  size: 40,
                  color: AppColors.softGrey,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                Translations.of('no_orders_yet', context),
                style: AppTextStyles.heading4.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                Translations.of('start_shopping_orders', context),
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.softGrey,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      color: AppColors.pitchBlack,
      onRefresh: () async => setState(() {}),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        physics: const BouncingScrollPhysics(),
        itemCount: orders.length,
        itemBuilder: (context, index) => _buildOrderCard(orders[index]),
      ),
    );
  }

  // ============================================================
  // ORDER CARD
  // ============================================================
  Widget _buildOrderCard(OrderModel order) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderGrey.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: AppColors.pitchBlack.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => _showOrderDetails(order),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          gradient: AppColors.softBlackGradient,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.receipt_outlined,
                          color: AppColors.pureWhite,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Translations.of('order_label', context).replaceAll('%s', order.orderNumber),
                            style: AppTextStyles.priceTextSmall.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatDate(order.orderDate),
                            style: AppTextStyles.bodyXSmall.copyWith(color: AppColors.softGrey),
                          ),
                        ],
                      ),
                    ],
                  ),
                  _buildStatusBadge(order.status),
                ],
              ),
            ),
          ),
          _buildProductsPreview(order),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 14),
            height: 1,
            color: AppColors.borderGrey.withValues(alpha: 0.3),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: order.status == OrderStatus.shipped
                ? Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              Translations.of('total_label', context),
                              style: AppTextStyles.bodyXSmall.copyWith(color: AppColors.softGrey),
                            ),
                            Text(
                              _formatPrice(order.totalPrice),
                              style: AppTextStyles.heading4.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _confirmReceived(order),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.pitchBlack,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.pitchBlack.withValues(
                                  alpha: 0.15,
                                ),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.qr_code_scanner_rounded,
                                color: AppColors.pureWhite,
                                size: 16,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Konfirmasi & Garansi',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  color: AppColors.pureWhite,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total',
                                  style: AppTextStyles.bodyXSmall.copyWith(color: AppColors.softGrey),
                                ),
                                Text(
                                  _formatPrice(order.totalPrice),
                                  style: AppTextStyles.heading4.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTap: () => _showOrderDetails(order),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.lightGrey.withValues(
                                  alpha: 0.5,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.borderGrey),
                              ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        Translations.of('order_detail', context),
                                        style: AppTextStyles.caption.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.pitchBlack,
                                        ),
                                      ),
                                      SizedBox(width: 4),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 14,
                                        color: AppColors.pitchBlack,
                                      ),
                                    ],
                                  ),
                            ),
                          ),
                        ],
                      ),
                      if (order.status == OrderStatus.delivered) ...[
                        const SizedBox(height: 8),
                        _buildWarrantyBadge(order),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (_db
                                .getComplaints()
                                .where((c) => c['orderId'] == order.id)
                                .isEmpty)
                              GestureDetector(
                                onTap: () => _openComplaint(order),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.error.withValues(
                                      alpha: 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: AppColors.error.withValues(
                                        alpha: 0.2,
                                      ),
                                    ),
                                  ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.feedback_outlined,
                                          size: 14,
                                          color: AppColors.error,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          Translations.of('complain', context),
                                          style: AppTextStyles.caption.copyWith(
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.error,
                                          ),
                                        ),
                                      ],
                                    ),
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.lightGrey,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.borderGrey,
                                  ),
                                ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_circle,
                                        size: 14,
                                        color: AppColors.softGrey,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        Translations.of('already_complained', context),
                                        style: AppTextStyles.labelSmall.copyWith(color: AppColors.softGrey),
                                      ),
                                    ],
                                  ),
                              ),
                            _buildReviewButton(order),
                          ],
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(OrderStatus status) {
    final text = status.displayName;
    Color bg;
    Color fg;
    switch (status) {
      case OrderStatus.pending:
        bg = const Color(0xFFF3F4F6);
        fg = AppColors.darkGrey;
        break;
      case OrderStatus.paid:
        bg = const Color(0xFFE8F1FF);
        fg = const Color(0xFF2563EB);
        break;
      case OrderStatus.processing:
        bg = const Color(0xFFFFF7ED);
        fg = const Color(0xFFEA580C);
        break;
      case OrderStatus.shipped:
        bg = const Color(0xFFF5F3FF);
        fg = const Color(0xFF7C3AED);
        break;
      case OrderStatus.delivered:
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF059669);
        break;
      case OrderStatus.cancelled:
        bg = const Color(0xFFFEF2F2);
        fg = const Color(0xFFDC2626);
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.15)),
      ),
      child: Text(
        text,
        style: AppTextStyles.labelSmall.copyWith(
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildProductsPreview(OrderModel order) {
    if (order.items.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            height: 56,
            child: Stack(
              children: [
                for (int i = 0; i < order.items.take(3).length; i++)
                  Positioned(
                    left: i * 16.0,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.lightGrey,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.pureWhite,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.pitchBlack.withValues(alpha: 0.06),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ProductImage(
                        imageUrl: order.items[i].imageUrl,
                        width: 48,
                        height: 48,
                        borderRadius: 8,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order.items.isNotEmpty ? order.items.first.name : '',
                  style: AppTextStyles.labelMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.pitchBlack,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  order.items.length > 1
                      ? Translations.of('more_items', context).replaceAll('%s', '${order.items.length - 1}')
                      : Translations.of('one_item', context),
                  style: AppTextStyles.bodyXSmall.copyWith(color: AppColors.softGrey),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.softGrey, size: 18),
        ],
      ),
    );
  }

  Widget _buildWarrantyBadge(OrderModel order) {
    if (order.isVerified && order.isWarrantyActive) {
      final days = order.warrantyRemaining?.inDays ?? 0;
      final hours = (order.warrantyRemaining?.inHours ?? 0).remainder(24);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.verified_user_rounded, size: 14, color: AppColors.success),
            const SizedBox(width: 6),
            Text(
              'Garansi Retur Aktif: $days Hari $hours Jam',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.success),
            ),
          ],
        ),
      );
    } else if (!order.isVerified) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.lightGrey,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.borderGrey),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.remove_circle_outline, size: 14, color: AppColors.softGrey),
            SizedBox(width: 6),
            Text(
              'Tanpa Garansi (Kemasan Tidak Diverifikasi)',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.softGrey),
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.lightGrey,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.borderGrey),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timer_off_outlined, size: 14, color: AppColors.softGrey),
            SizedBox(width: 6),
            Text(
              'Masa Garansi Retur 7 Hari Berakhir',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.softGrey),
            ),
          ],
        ),
      );
    }
  }

  void _showOrderDetails(OrderModel order) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _OrderDetailsSheet(
        order: order,
        onConfirmReceived: order.status == OrderStatus.shipped
            ? () {
                Navigator.pop(context);
                _confirmReceived(order);
              }
            : null,
      ),
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _formatPrice(double price) {
    return 'Rp ${price.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
  }
}

class _TabItem {
  final String label;
  final String? status;
  const _TabItem({required this.label, this.status});
}

class _DashLinePainter extends CustomPainter {
  final Color color;
  _DashLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    const dashWidth = 4.0;
    const dashGap = 3.0;
    double startY = 0;
    while (startY < size.height) {
      canvas.drawLine(
        Offset(0, startY),
        Offset(0, (startY + dashWidth).clamp(0, size.height)),
        paint,
      );
      startY += dashWidth + dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _OrderDetailsSheet extends StatelessWidget {
  final OrderModel order;
  final VoidCallback? onConfirmReceived;
  const _OrderDetailsSheet({required this.order, this.onConfirmReceived});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: const BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderGrey,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  Translations.of('order_detail', context),
                  style: AppTextStyles.heading4.copyWith(fontWeight: FontWeight.w700),
                ),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.lightGrey,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      size: 18,
                      color: AppColors.pitchBlack,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.borderGrey),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderCard(),
                  const SizedBox(height: 16),
                  _buildSection(
                    'Alamat Pengiriman',
                    Icons.location_on_outlined,
                    [
                      const SizedBox(height: 6),
                      Text(
                        order.userName,
                        style: AppTextStyles.priceTextSmall.copyWith(color: AppColors.pitchBlack),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        order.userPhone,
                        style: AppTextStyles.caption,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        order.userAddress,
                        style: AppTextStyles.caption.copyWith(height: 1.4),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildSection(
                    'Produk (${order.items.length})',
                    Icons.shopping_bag_outlined,
                    [
                      const SizedBox(height: 10),
                      ...order.items.map(
                        (item) => Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.lightGrey.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.borderGrey.withValues(
                                alpha: 0.3,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: AppColors.lightGrey,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: ProductImage(
                                  imageUrl: item.imageUrl,
                                  width: 56,
                                  height: 56,
                                  borderRadius: 8,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: AppTextStyles.labelMedium.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.pitchBlack,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Rp ${item.price.toStringAsFixed(0)}',
                                      style: AppTextStyles.labelMedium.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.pitchBlack,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildSummaryCard(),
                  const SizedBox(height: 12),
                  _buildShippingTimeline(context),
                  if (onConfirmReceived != null) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: onConfirmReceived,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.pitchBlack,
                          foregroundColor: AppColors.pureWhite,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                        label: const Text(
                          'Konfirmasi Selesai & Garansi',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final bytes = await PdfGenerator.generateShippingLabelWithQr(order);
                          await PdfGenerator.saveAndOpenPdf(bytes, 'invoice_${order.orderNumber}.pdf');
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Gagal unduh invoice: $e')),
                          );
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.pitchBlack,
                        side: const BorderSide(color: AppColors.pitchBlack, width: 1.2),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.receipt_long_rounded, size: 18),
                      label: const Text(
                        'Cetak / Unduh Invoice & Label',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.blackGradient,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppColors.pitchBlack.withValues(alpha: 0.15),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.pureWhite.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.receipt_long,
                  color: AppColors.pureWhite,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pesanan ${order.orderNumber}',
                      style: AppTextStyles.priceText.copyWith(color: AppColors.pureWhite),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      order.statusDisplay,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.pureWhite.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.pureWhite.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _formatDate(order.orderDate),
                  style: AppTextStyles.bodyXSmall.copyWith(color: AppColors.pureWhite),
                ),
              ),
            ],
          ),
          // Show courier and tracking info for shipped orders
          if (order.courier != null && order.courier!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.pureWhite.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.local_shipping,
                      color: AppColors.pureWhite,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${order.courier} ${order.courierService ?? ''}',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.pureWhite,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (order.trackingNumber != null && order.trackingNumber!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text(
                                'No. Resi: ',
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.pureWhite.withValues(alpha: 0.7),
                                ),
                              ),
                              Text(
                                order.trackingNumber!,
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: AppColors.pureWhite,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSection(String title, IconData icon, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: AppColors.softBlackGradient,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 14, color: AppColors.pureWhite),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: AppTextStyles.priceTextSmall.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        ...children,
      ],
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.lightGrey.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderGrey.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          _buildSummaryRow(
            'Subtotal',
            _formatPrice(order.totalPrice - order.shippingCost),
          ),
          const SizedBox(height: 6),
          _buildSummaryRow(
            'Pengiriman',
            order.shippingCost == 0
                ? 'GRATIS'
                : _formatPrice(order.shippingCost),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: AppColors.borderGrey),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total',
                style: AppTextStyles.bodyLarge.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.pitchBlack,
                ),
              ),
              Text(
                _formatPrice(order.totalPrice),
                style: AppTextStyles.heading4.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.softGrey),
        ),
        Text(
          value,
          style: AppTextStyles.labelMedium.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.pitchBlack,
          ),
        ),
      ],
    );
  }

  Widget _buildShippingTimeline(BuildContext ctx) {
    final isPast = <bool>[
      order.status == OrderStatus.processing ||
          order.status == OrderStatus.shipped ||
          order.status == OrderStatus.delivered,
      order.status == OrderStatus.shipped ||
          order.status == OrderStatus.delivered,
      order.status == OrderStatus.delivered,
    ];
    final isCurrent = <bool>[
      order.status == OrderStatus.paid,
      order.status == OrderStatus.processing,
      order.status == OrderStatus.shipped,
    ];
    final dates = <String?>[
      order.status == OrderStatus.processing ||
              order.status == OrderStatus.shipped ||
              order.status == OrderStatus.delivered
          ? _formatDate(order.paymentDate ?? order.orderDate)
          : null,
      order.shippedDate != null ? _formatDate(order.shippedDate!) : null,
      order.deliveredDate != null ? _formatDate(order.deliveredDate!) : null,
    ];

    final steps = [
      (Translations.of('package_packed', ctx), Icons.inventory_2_rounded),
      (Translations.of('package_shipped', ctx), Icons.local_shipping_rounded),
      (Translations.of('package_received', ctx), Icons.check_circle_rounded),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.lightGrey.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderGrey.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  gradient: AppColors.softBlackGradient,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.local_shipping_rounded,
                  size: 14,
                  color: AppColors.pureWhite,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                Translations.of('shipping_status', ctx),
                style: AppTextStyles.priceTextSmall.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < steps.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 18),
                child: SizedBox(
                  height: 24,
                  child: CustomPaint(
                    size: const Size(2, 24),
                    painter: _DashLinePainter(
                      color: isPast[i]
                          ? AppColors.pitchBlack
                          : AppColors.borderGrey,
                    ),
                  ),
                ),
              ),
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: isPast[i] || isCurrent[i]
                        ? AppColors.blackGradient
                        : null,
                    color: isPast[i] || isCurrent[i]
                        ? null
                        : AppColors.borderGrey.withValues(alpha: 0.4),
                    shape: BoxShape.circle,
                    boxShadow: isCurrent[i]
                        ? [
                            BoxShadow(
                              color: AppColors.pitchBlack.withValues(
                                alpha: 0.15,
                              ),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    steps[i].$2,
                    size: 16,
                    color: isPast[i] || isCurrent[i]
                        ? AppColors.pureWhite
                        : AppColors.softGrey,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[i].$1,
                        style: AppTextStyles.labelMedium.copyWith(
                          fontWeight: isPast[i] || isCurrent[i]
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isPast[i] || isCurrent[i]
                              ? AppColors.pitchBlack
                              : AppColors.softGrey,
                        ),
                      ),
                      if (dates[i] != null)
                        Text(
                          dates[i]!,
                          style: AppTextStyles.bodyXSmall.copyWith(
                            color: isPast[i] || isCurrent[i]
                                ? AppColors.softGrey
                                : AppColors.borderGrey,
                          ),
                        ),
                    ],
                  ),
                ),
                if (isPast[i])
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppColors.pitchBlack.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check,
                      size: 12,
                      color: AppColors.pitchBlack,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _formatPrice(double price) {
    return 'Rp ${price.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
  }
}

class _OrderVerificationSheet extends StatefulWidget {
  final OrderModel order;
  final VoidCallback onVerified;

  const _OrderVerificationSheet({
    required this.order,
    required this.onVerified,
  });

  @override
  State<_OrderVerificationSheet> createState() => _OrderVerificationSheetState();
}

class _OrderVerificationSheetState extends State<_OrderVerificationSheet> {
  final _codeController = TextEditingController();
  bool _isVerifying = false;
  bool _showNoBoxConfirmation = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _openCameraScanner() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (ctx) => QrScannerScreen(
          expectedOrderNumber: widget.order.orderNumber,
          expectedManualCode: widget.order.manualCode,
          expectedQrToken: widget.order.qrToken,
        ),
      ),
    );
    if (result != null && result.isNotEmpty) {
      _codeController.text = result;
      _verifyWithCode();
    }
  }

  Future<void> _pickFromGalleryDirect() async {
    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );
      if (image == null) return;

      setState(() {
        _isVerifying = true;
        _errorMessage = null;
      });

      String? detectedCode;

      // 1. Pure Dart decoder (100% jalan di Windows Desktop, Web, Android, iOS)
      try {
        final bytes = await image.readAsBytes();
        detectedCode = QrDecoderService.decodeFromBytes(bytes);
      } catch (_) {}

      // 2. Mobile scanner fallback (Android / iOS)
      if (detectedCode == null || detectedCode.isEmpty) {
        try {
          final controller = MobileScannerController(
            formats: const [BarcodeFormat.qrCode],
          );
          final capture = await controller.analyzeImage(
            image.path,
            formats: const [BarcodeFormat.qrCode],
          );
          await controller.dispose();
          if (capture != null && capture.barcodes.isNotEmpty) {
            for (final b in capture.barcodes) {
              final val = b.rawValue;
              if (val != null && val.trim().isNotEmpty) {
                detectedCode = val.trim();
                break;
              }
            }
          }
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() => _isVerifying = false);

      if (detectedCode != null && detectedCode.isNotEmpty) {
        _codeController.text = detectedCode;
        _verifyWithCode();
        return;
      }

      setState(() {
        _errorMessage =
            'Tidak ditemukan kode QR pada foto tersebut. Pastikan foto tegak lurus dan jelas, atau masukkan kode manual.';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isVerifying = false;
          _errorMessage = 'Gagal menganalisis foto: $e';
        });
      }
    }
  }

  void _verifyWithCode() async {
    final entered = _codeController.text.trim().toUpperCase();
    if (entered.isEmpty) {
      setState(() => _errorMessage = 'Masukkan kode verifikasi dari stiker paket');
      return;
    }

    final manualCode = (widget.order.manualCode ?? '').trim().toUpperCase();
    final qrToken = (widget.order.qrToken ?? '').trim().toUpperCase();
    final orderNum = widget.order.orderNumber.trim().toUpperCase();

    // Validasi apakah kode cocok dengan kode manual atau token QR atau mengandung no pesanan
    final isMatch = (manualCode.isNotEmpty &&
            (entered == manualCode || entered.contains(manualCode))) ||
        (qrToken.isNotEmpty &&
            (entered == qrToken || entered.contains(qrToken))) ||
        (orderNum.isNotEmpty &&
            entered.contains('VERIF') &&
            entered.contains(orderNum));

    if (!isMatch) {
      setState(() {
        _errorMessage = 'Kode verifikasi tidak cocok dengan stiker paket pesanan ini.';
      });
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    final now = DateTime.now();
    final warrantyExp = now.add(const Duration(days: 7));

    await OrderRepository.completeOrderWithVerification(
      orderId: widget.order.id,
      isVerified: true,
      verifiedAt: now,
      warrantyExpiresAt: warrantyExp,
    );

    if (!mounted) return;
    Navigator.pop(context);
    widget.onVerified();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.verified_rounded, color: AppColors.success, size: 26),
            SizedBox(width: 8),
            Text('Paket Terverifikasi!', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ],
        ),
        content: Text(
          'Pesanan ${widget.order.orderNumber} telah berhasil diselesaikan.\n\n🛡️ Garansi 7 Hari Anda telah AKTIF! Jika ada kendala produk, Anda berhak mengajukan retur atau komplain hingga 7 hari ke depan.',
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.pitchBlack,
              foregroundColor: AppColors.pureWhite,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _completeWithoutWarranty() async {
    setState(() => _isVerifying = true);

    await OrderRepository.completeOrderWithVerification(
      orderId: widget.order.id,
      isVerified: false,
      verifiedAt: DateTime.now(),
      warrantyExpiresAt: null,
    );

    if (!mounted) return;
    Navigator.pop(context);
    widget.onVerified();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pesanan diselesaikan tanpa garansi. Anda dapat memberikan review produk.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        top: 20,
        left: 20,
        right: 20,
      ),
      decoration: const BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderGrey,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: AppColors.blackGradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.qr_code_scanner_rounded, color: AppColors.pureWhite, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Konfirmasi Penerimaan Paket',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.pitchBlack),
                      ),
                      Text(
                        'No. Pesanan: ${widget.order.orderNumber}',
                        style: const TextStyle(fontSize: 13, color: AppColors.softGrey),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            if (!_showNoBoxConfirmation) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.lightGrey.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderGrey),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.shield_outlined, size: 16, color: AppColors.pitchBlack),
                        SizedBox(width: 6),
                        Text(
                          'Aktivasi Garansi Retur 7 Hari',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.pitchBlack),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Pindai stiker QR pada paket menggunakan kamera, pilih foto dari galeri, atau ketik kode manual.',
                      style: TextStyle(fontSize: 12, color: AppColors.softGrey, height: 1.4),
                    ),
                    const SizedBox(height: 14),

                    // Opsi Scan Kamera & Foto Galeri
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _isVerifying ? null : _openCameraScanner,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.pitchBlack,
                              foregroundColor: AppColors.pureWhite,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              elevation: 0,
                            ),
                            icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                            label: const Text(
                              'Scan Kamera',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isVerifying ? null : _pickFromGalleryDirect,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.pitchBlack,
                              backgroundColor: AppColors.pureWhite,
                              side: const BorderSide(color: AppColors.borderGrey, width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.photo_library_outlined, size: 18),
                            label: const Text(
                              'Foto Galeri',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Expanded(child: Divider(color: AppColors.borderGrey)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            'ATAU KODE MANUAL',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.softGrey),
                          ),
                        ),
                        const Expanded(child: Divider(color: AppColors.borderGrey)),
                      ],
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: _codeController,
                      textCapitalization: TextCapitalization.characters,
                      style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 2, fontSize: 16),
                      decoration: InputDecoration(
                        hintText: 'Contoh: VERIF-1234',
                        hintStyle: const TextStyle(color: AppColors.softGrey, letterSpacing: 0, fontSize: 14),
                        filled: true,
                        fillColor: AppColors.pureWhite,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: AppColors.borderGrey),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: AppColors.pitchBlack, width: 1.5),
                        ),
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _errorMessage!,
                        style: const TextStyle(color: AppColors.error, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _isVerifying ? null : _verifyWithCode,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.pitchBlack,
                    foregroundColor: AppColors.pureWhite,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  icon: _isVerifying
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white)))
                      : const Icon(Icons.verified_user_rounded, size: 18),
                  label: const Text('Verifikasi & Aktifkan Garansi', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: () => setState(() => _showNoBoxConfirmation = true),
                  child: const Text(
                    'Bungkus paket sudah dibuang atau hilang?',
                    style: TextStyle(fontSize: 13, color: AppColors.softGrey, decoration: TextDecoration.underline),
                  ),
                ),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, size: 20, color: AppColors.error),
                        SizedBox(width: 8),
                        Text(
                          'Peringatan Garansi & Retur',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.error),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Jika Anda menyelesaikan pesanan tanpa verifikasi stiker paket kemasan, Anda TIDAK DAPAT mengajukan komplain atau retur barang. Anda hanya dapat memberikan ulasan produk.\n\nApakah Anda tetap ingin menyelesaikan pesanan?',
                      style: TextStyle(fontSize: 13, color: AppColors.pitchBlack, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => _showNoBoxConfirmation = false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.pitchBlack,
                        side: const BorderSide(color: AppColors.borderGrey),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Kembali', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isVerifying ? null : _completeWithoutWarranty,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: AppColors.pureWhite,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: _isVerifying
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white)))
                          : const Text('Tetap Selesai', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
