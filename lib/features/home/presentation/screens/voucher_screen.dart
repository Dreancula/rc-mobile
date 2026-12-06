import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/database/hive_db.dart';
import '../../../../core/models/notification_model.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/constants/app_constants.dart';

class VoucherScreen extends StatefulWidget {
  const VoucherScreen({super.key});

  @override
  State<VoucherScreen> createState() => _VoucherScreenState();
}

class _VoucherScreenState extends State<VoucherScreen>
    with SingleTickerProviderStateMixin {
  final HiveDb _db = HiveDb.instance;
  final TextEditingController _refCodeCtrl = TextEditingController();
  late TabController _tabController;
  List<Map<String, dynamic>> _myVouchers = [];
  List<Map<String, dynamic>> _pointVouchers = [];
  int _pointsBalance = 0;
  String _myReferralCode = '...';
  bool _isClaimingRef = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
    _loadReferralAndSync();
  }

  @override
  void dispose() {
    _refCodeCtrl.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadReferralAndSync() async {
    final session = _db.getUserSession();
    final email = session?['email']?.toString() ?? '';
    final name = session?['name']?.toString() ?? 'User';
    if (email.isNotEmpty) {
      final code = await SupabaseService.getOrCreateReferralCode(email, name);
      // Tarik voucher & poin terbaru dari Supabase (kalau dapat reward referral dari HP lain!)
      final remoteUser = await SupabaseService.getUserByEmail(email);
      if (remoteUser != null) {
        await _db.usersBox.put(email, remoteUser);
      }
      final remoteVouchers = await SupabaseService.getVouchers();
      for (final rv in remoteVouchers) {
        await _db.vouchersBox.put(rv['id'], rv);
      }
      final remoteNotifs = await SupabaseService.getNotifications(recipient: email);
      NotificationModel? unreadReferralNotif;
      for (final rn in remoteNotifs) {
        await _db.notificationsBox.put(rn.id, rn.toMap());
        if (!rn.isRead && rn.type == NotificationType.referralReward) {
          unreadReferralNotif ??= rn;
        }
      }
      if (mounted) {
        setState(() => _myReferralCode = code);
        _loadData();
        if (unreadReferralNotif != null) {
          final n = unreadReferralNotif;
          await _db.markNotificationAsRead(n.id);
          if (mounted) {
            _showRewardDialog(n.title, n.body);
          }
        }
      }
    }
  }

  void _showRewardDialog(String title, String body) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.card_giftcard_rounded,
                color: Color(0xFF7C3AED), size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Text(
          body,
          style: const TextStyle(fontSize: 13.5, height: 1.45),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.pitchBlack,
              foregroundColor: AppColors.pureWhite,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Mantap!'),
          ),
        ],
      ),
    );
  }

  Future<void> _claimReferral() async {
    final code = _refCodeCtrl.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masukkan kode referral teman terlebih dahulu'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final email = _db.getUserSession()?['email']?.toString() ?? '';
    if (email.isEmpty) return;

    setState(() => _isClaimingRef = true);
    final res = await SupabaseService.claimReferralCode(
      code: code,
      claimerEmail: email,
    );

    if (!mounted) return;
    setState(() => _isClaimingRef = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ?? ''),
        backgroundColor:
            res['success'] == true ? AppColors.success : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );

    if (res['success'] == true) {
      _refCodeCtrl.clear();
      _loadData();
      _showRewardDialog(
        '🎉 Kode Referral Berhasil Diklaim!',
        res['message']?.toString() ??
            'Kamu mendapatkan Voucher Diskon 15%!',
      );
    }
  }

  void _loadData() {
    final email = _db.getUserSession()?['email']?.toString() ?? '';
    final all = _db.getActiveVouchers();
    final redeemed = _db.getRedeemedVoucherIds();
    setState(() {
      _myVouchers = all
          .where((v) =>
              redeemed.contains(v['id']) ||
              (email.isNotEmpty && v['ownerEmail'] == email))
          .toList();
      _pointVouchers = all.where((v) => v['isPointExchange'] == true).toList();
      _pointsBalance = _db.getPointsBalance();
    });
  }

  Future<void> _redeemVoucher(Map<String, dynamic> v) async {
    final cost = v['pointCost'] as int? ?? 0;
    if (_pointsBalance < cost) return;
    final name = v['name'] as String? ?? '';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Tukar Poin'),
        content: Text('Tukarkan ${cost} poin untuk mendapatkan voucher "$name"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.pitchBlack,
              foregroundColor: AppColors.pureWhite,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Tukarkan'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _db.deductPoints(cost);
      await _db.addRedeemedVoucherId(v['id'] as String? ?? '');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Voucher "$name" berhasil ditukarkan!'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
        _loadData();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pureWhite,
      appBar: AppBar(
        backgroundColor: AppColors.pureWhite,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.primaryBlack),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Voucher', style: AppTextStyles.heading4),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Sinkronkan Poin & Voucher',
            icon: const Icon(Icons.refresh_rounded, color: AppColors.primaryBlack),
            onPressed: _loadReferralAndSync,
          ),
        ],
      ),
      body: Column(
        children: [
          // Points Balance Card
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: AppColors.blackGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.stars_rounded, color: AppColors.pureWhite, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Saldo Poin',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.pureWhite.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$_pointsBalance Poin',
                        style: AppTextStyles.heading4.copyWith(
                          color: AppColors.pureWhite,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_pointVouchers.isNotEmpty)
                  Text(
                    '${_pointVouchers.length} voucher tersedia',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.pureWhite.withValues(alpha: 0.6),
                    ),
                  ),
              ],
            ),
          ),
          // Referral Code Card
          Container(
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.offWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderGrey),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.card_giftcard_rounded,
                        size: 16, color: AppColors.pitchBlack),
                    const SizedBox(width: 6),
                    const Text(
                      'Kode Referral Anda:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGrey,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.pitchBlack,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _myReferralCode,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.pureWhite,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: _myReferralCode));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Kode $_myReferralCode disalin!'),
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                      child: const Row(
                        children: [
                          Icon(Icons.copy_rounded,
                              size: 14, color: AppColors.pitchBlack),
                          SizedBox(width: 4),
                          Text(
                            'Salin',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.pitchBlack,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.pureWhite,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.borderGrey),
                        ),
                        child: TextField(
                          controller: _refCodeCtrl,
                          textCapitalization: TextCapitalization.characters,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Masukkan kode referral teman...',
                            hintStyle: TextStyle(
                                fontSize: 12, color: AppColors.softGrey),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 10, vertical: 10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 40,
                      child: ElevatedButton(
                        onPressed: _isClaimingRef ? null : _claimReferral,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.pitchBlack,
                          foregroundColor: AppColors.pureWhite,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        child: _isClaimingRef
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Klaim 15%',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Tab Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.lightGrey.withValues(alpha: 0.6),
                ),
                child: TabBar(
                  controller: _tabController,
                  isScrollable: false,
                  indicator: BoxDecoration(
                    color: AppColors.pitchBlack,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: AppColors.pureWhite,
                  unselectedLabelColor: AppColors.softGrey,
                  labelStyle: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.w600),
                  unselectedLabelStyle: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.w500),
                  tabs: [
                    Tab(text: 'Voucher Saya (${_myVouchers.length})'),
                    Tab(text: 'Tukar Poin (${_pointVouchers.length})'),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildRegularTab(),
                _buildPointTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegularTab() {
    if (_myVouchers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.confirmation_num_outlined, size: 64, color: AppColors.softGrey),
            const SizedBox(height: 16),
            Text(
              'Belum ada voucher',
              style: AppTextStyles.heading4.copyWith(color: AppColors.softGrey),
            ),
            const SizedBox(height: 8),
            Text(
              'Tukarkan poin kamu untuk mendapatkan voucher',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.softGrey),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _myVouchers.length,
      itemBuilder: (context, index) => _buildVoucherCard(_myVouchers[index]),
    );
  }

  Widget _buildPointTab() {
    if (_pointVouchers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.card_giftcard_outlined, size: 64, color: AppColors.softGrey),
            const SizedBox(height: 16),
            Text(
              'Belum ada voucher tukar poin',
              style: AppTextStyles.heading4.copyWith(color: AppColors.softGrey),
            ),
            const SizedBox(height: 8),
            Text(
              'Voucher penukaran poin akan muncul di sini',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.softGrey),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _pointVouchers.length,
      itemBuilder: (context, index) => _buildPointVoucherCard(_pointVouchers[index]),
    );
  }

  Widget _buildVoucherCard(Map<String, dynamic> v) {
    final percent = (v['discountPercent'] as num?)?.toDouble() ?? 0;
    final name = v['name'] as String? ?? '';
    final createdAt = v['createdAt'] as String? ?? '';
    final date = DateTime.tryParse(createdAt);

    return Container(
      margin: const EdgeInsets.only(bottom: AppConstants.spacingM),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(AppConstants.radiusM),
        border: Border.all(color: AppColors.primaryBlack, width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: 80,
            padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingM),
            decoration: BoxDecoration(
              color: AppColors.primaryBlack,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(AppConstants.radiusM - 1),
                bottomLeft: Radius.circular(AppConstants.radiusM - 1),
              ),
            ),
            child: Column(
              children: [
                const Icon(Icons.confirmation_num, color: AppColors.pureWhite, size: 28),
                const SizedBox(height: 4),
                Text(
                  '${percent.toStringAsFixed(0)}%',
                  style: AppTextStyles.heading4.copyWith(
                    color: AppColors.pureWhite,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppConstants.spacingM),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: AppTextStyles.labelLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Diskon ${percent.toStringAsFixed(0)}% untuk semua produk',
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.softGrey),
                  ),
                  if (date != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Tersedia sejak ${date.day}/${date.month}/${date.year}',
                      style: AppTextStyles.caption.copyWith(color: AppColors.softGrey),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppConstants.spacingM),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppConstants.radiusRound),
              ),
              child: Text(
                'Aktif',
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPointVoucherCard(Map<String, dynamic> v) {
    final percent = (v['discountPercent'] as num?)?.toDouble() ?? 0;
    final name = v['name'] as String? ?? '';
    final cost = v['pointCost'] as int? ?? 0;
    final canRedeem = _pointsBalance >= cost;

    return Container(
      margin: const EdgeInsets.only(bottom: AppConstants.spacingM),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(AppConstants.radiusM),
        border: Border.all(
          color: canRedeem ? AppColors.pitchBlack : AppColors.borderGrey,
          width: canRedeem ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 80,
            padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingM),
            decoration: BoxDecoration(
              gradient: AppColors.blackGradient,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(AppConstants.radiusM - 1),
                bottomLeft: Radius.circular(AppConstants.radiusM - 1),
              ),
            ),
            child: Column(
              children: [
                const Icon(Icons.card_giftcard, color: AppColors.pureWhite, size: 26),
                const SizedBox(height: 4),
                Text(
                  '${percent.toStringAsFixed(0)}%',
                  style: AppTextStyles.heading4.copyWith(
                    color: AppColors.pureWhite,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppConstants.spacingM),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: AppTextStyles.labelLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Diskon ${percent.toStringAsFixed(0)}% untuk semua produk',
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.softGrey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$cost poin',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.pitchBlack,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppConstants.spacingM),
            child: GestureDetector(
              onTap: canRedeem ? () => _redeemVoucher(v) : null,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: canRedeem ? AppColors.pitchBlack : AppColors.lightGrey,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  canRedeem ? 'Tukar' : 'Kurang',
                  style: AppTextStyles.caption.copyWith(
                    color: canRedeem ? AppColors.pureWhite : AppColors.softGrey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
