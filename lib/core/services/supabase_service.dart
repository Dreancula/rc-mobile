import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/hive_db.dart';
import '../models/notification_model.dart';
import '../../features/home/domain/models/category_model.dart';
import '../../features/home/domain/models/product_model.dart';
import '../../features/home/domain/models/order_model.dart';
import '../../features/home/domain/models/chat_message_model.dart';

class SupabaseService {
  static const String supabaseUrl = 'https://auyclavwhmlpwbixgrrs.supabase.co';
  static const String supabaseAnonKey =
      'sb_publishable_s6udbVaN5Hh4QrHvGiOuog_gNxAMWbL';

  /// Initialize Supabase
  static Future<void> init() async {
    try {
      await Supabase.initialize(
        url: supabaseUrl,
        anonKey: supabaseAnonKey,
      );
      debugPrint('âœ… Supabase initialized successfully!');
    } catch (e) {
      debugPrint('âš ï¸ Error initializing Supabase: $e');
    }
  }

  /// Direct client getter
  static SupabaseClient get client => Supabase.instance.client;

  // ==================== CATEGORIES ====================

  /// Fetch all categories from Supabase
  static Future<List<CategoryModel>> getCategories() async {
    try {
      final response = await client
          .from('categories')
          .select()
          .order('name', ascending: true);
      return (response as List)
          .map((item) => CategoryModel.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('âš ï¸ Failed to fetch categories from Supabase: $e');
      return [];
    }
  }

  // ==================== PRODUCTS ====================

  /// Fetch all active products from Supabase
  static Future<List<ProductModel>> getActiveProducts() async {
    try {
      final response = await client
          .from('products')
          .select()
          .eq('is_active', true)
          .order('name', ascending: true);
      return (response as List)
          .map((item) => ProductModel.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('?? Failed to fetch products from Supabase: $e');
      return [];
    }
  }

  /// Fetch all products (including inactive) from Supabase.
  static Future<List<ProductModel>> getAllProducts() async {
    try {
      final response = await client
          .from('products')
          .select()
          .order('name', ascending: true);
      return (response as List)
          .map((item) => ProductModel.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('?? Failed to fetch all products from Supabase: $e');
      return [];
    }
  }

  /// Upload a product image (bytes) to Supabase Storage and return a public URL.
  /// Works on web, mobile, and desktop.
  static Future<String?> uploadProductImageBytes(
    Uint8List bytes, {
    String? fileNameHint,
  }) async {
    try {
      final hint = (fileNameHint ?? '').toLowerCase();
      final ext = hint.contains('.') ? hint.split('.').last : 'jpg';
      final safeExt = (ext.isNotEmpty && ext.length <= 5) ? ext : 'jpg';
      final contentType = switch (safeExt) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/jpeg',
      };
      final fileName =
          'products/${DateTime.now().millisecondsSinceEpoch}_${bytes.length}.$safeExt';
      await client.storage.from('product-images').uploadBinary(
            fileName,
            bytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: contentType,
            ),
          );
      final publicUrl =
          client.storage.from('product-images').getPublicUrl(fileName);
      return publicUrl;
    } catch (e) {
      debugPrint('?? Failed to upload product image bytes: $e');
      return null;
    }
  }

  /// Backward-compatible wrapper. Prefer uploadProductImageBytes.
  static Future<String?> uploadProductImage(String localPath, {Uint8List? bytes}) async {
    if (localPath.startsWith('http://') || localPath.startsWith('https://')) {
      return localPath;
    }
    if (localPath.startsWith('assets/')) return localPath;
    if (bytes != null) {
      return uploadProductImageBytes(bytes, fileNameHint: localPath);
    }
    // No bytes provided; cannot safely read local path on web.
    return null;
  }

  /// Insert or update product to Supabase
  static Future<bool> upsertProduct(ProductModel product) async {
    try {
      await client.from('products').upsert(product.toSupabaseMap());
      return true;
    } catch (e) {
      debugPrint('⚠️ Failed to upsert product in Supabase: ');
      return false;
    }
  }

  /// Delete product from Supabase
  static Future<bool> deleteProduct(String productId) async {
    try {
      await client.from('products').delete().eq('id', productId);
      return true;
    } catch (e) {
      debugPrint('âš ï¸ Failed to delete product from Supabase: $e');
      return false;
    }
  }

  // ==================== ORDERS ====================

  /// Fetch all orders from Supabase
  static Future<List<OrderModel>> getOrders() async {
    try {
      final response = await client
          .from('orders')
          .select()
          .order('order_date', ascending: false);
      return (response as List)
          .map((e) => OrderModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      debugPrint('âš ï¸ Failed to fetch orders from Supabase: $e');
      return [];
    }
  }

  /// Insert or update order in Supabase
  static Future<bool> upsertOrder(OrderModel order) async {
    try {
      await client.from('orders').upsert(order.toSupabaseMap());
      return true;
    } catch (e) {
      debugPrint('âš ï¸ Failed to upsert order in Supabase: $e');
      return false;
    }
  }

  // ==================== COMPLAINTS ====================

  /// Fetch all complaints from Supabase
  static Future<List<Map<String, dynamic>>> getComplaints() async {
    try {
      final response = await client
          .from('complaints')
          .select()
          .order('created_at', ascending: false);
      return (response as List).map((raw) {
        final m = Map<String, dynamic>.from(raw as Map);
        return {
          'id': m['id']?.toString() ?? '',
          'orderId': m['order_id']?.toString() ?? '',
          'orderNumber': m['order_number']?.toString() ?? '',
          'orderTotal': (m['order_total'] as num?)?.toDouble() ?? 0.0,
          'userEmail': m['user_email']?.toString() ?? '',
          'userName': m['user_name']?.toString() ?? '',
          'description': m['description']?.toString() ?? '',
          'photos': (m['photos'] as List?)?.map((e) => e.toString()).toList() ?? <String>[],
          'aiTriage': m['ai_triage'],
          'status': m['status']?.toString() ?? 'pending',
          'refundAmount': (m['refund_amount'] as num?)?.toDouble() ?? 0.0,
          'createdAt': m['created_at']?.toString() ?? DateTime.now().toIso8601String(),
          'resolvedAt': m['resolved_at']?.toString(),
        };
      }).toList();
    } catch (e) {
      debugPrint('âš ï¸ Failed to fetch complaints from Supabase: $e');
      return [];
    }
  }

  /// Insert or update complaint in Supabase
  static Future<bool> upsertComplaint(Map<String, dynamic> c) async {
    try {
      await client.from('complaints').upsert({
        'id': c['id'],
        'order_id': c['orderId'],
        'order_number': c['orderNumber'],
        'order_total': c['orderTotal'],
        'user_email': c['userEmail'],
        'user_name': c['userName'],
        'description': c['description'],
        'photos': c['photos'] ?? [],
        'ai_triage': c['aiTriage'],
        'status': c['status'] ?? 'pending',
        'refund_amount': c['refundAmount'] ?? 0,
        'created_at': c['createdAt'],
        'resolved_at': c['resolvedAt'],
      });
      return true;
    } catch (e) {
      debugPrint('âš ï¸ Failed to upsert complaint in Supabase: $e');
      return false;
    }
  }

  // ==================== USERS (app_users) ====================

  static String generateReferralCode(String name, String email) {
    final cleanName = name
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z]'), '');
    final prefix = cleanName.length >= 4
        ? cleanName.substring(0, 4)
        : (cleanName.isNotEmpty ? cleanName.padRight(4, 'X') : 'USER');
    final hash = (email.hashCode.abs() % 9000 + 1000).toString();
    return 'RC-$prefix$hash';
  }

  static Map<String, dynamic> _mapSupabaseUserToLocal(Map<String, dynamic> m) {
    return {
      'id': m['id']?.toString() ?? '',
      'name': m['name']?.toString() ?? '',
      'email': m['email']?.toString() ?? '',
      'password': m['password']?.toString() ?? '',
      'role': m['role']?.toString() ?? 'user',
      'isActive': m['is_active'] ?? true,
      'isEmailVerified': m['is_email_verified'] ?? false,
      'isPhoneVerified': m['is_email_verified'] ?? false,
      'address': m['address']?.toString() ?? '',
      'phone': m['phone']?.toString() ?? '',
      'province': m['province']?.toString() ?? '',
      'city': m['city']?.toString() ?? '',
      'walletBalance': (m['wallet_balance'] as num?)?.toDouble() ?? 0.0,
      'points': (m['points'] as num?)?.toInt() ?? 0,
      'pointsBalance': (m['points'] as num?)?.toInt() ?? 0,
      'referralCode': m['referral_code']?.toString(),
      'referredBy': m['referred_by']?.toString(),
      'redeemedVouchers': (m['redeemed_vouchers'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          <String>[],
    };
  }

  static Future<List<Map<String, dynamic>>> getUsers() async {
    try {
      final response = await client.from('app_users').select();
      return (response as List)
          .map((e) => _mapSupabaseUserToLocal(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      debugPrint('âš ï¸ Failed to fetch users from Supabase: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>?> getUserByEmail(String email) async {
    try {
      final response = await client
          .from('app_users')
          .select()
          .eq('email', email)
          .maybeSingle();
      if (response == null) return null;
      return _mapSupabaseUserToLocal(Map<String, dynamic>.from(response));
    } catch (e) {
      debugPrint('âš ï¸ Failed to fetch user $email from Supabase: $e');
      return null;
    }
  }

  static Future<bool> upsertUser(Map<String, dynamic> u) async {
    try {
      final email = u['email']?.toString() ?? '';
      if (email.isEmpty) return false;
      final name = u['name']?.toString() ?? 'User';
      final refCode = (u['referralCode']?.toString().isNotEmpty ?? false)
          ? u['referralCode'].toString()
          : generateReferralCode(name, email);

      await client.from('app_users').upsert({
        'email': email,
        'id': u['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
        'name': name,
        'password': u['password']?.toString() ?? '',
        'role': u['role']?.toString() ?? 'user',
        'is_active': u['isActive'] ?? true,
        'is_email_verified': u['isEmailVerified'] ?? u['isPhoneVerified'] ?? false,
        'address': u['address']?.toString() ?? '',
        'phone': u['phone']?.toString() ?? '',
        'province': u['province']?.toString() ?? '',
        'city': u['city']?.toString() ?? '',
        'wallet_balance': (u['walletBalance'] as num?)?.toDouble() ?? 0.0,
        'points': ((u['points'] ?? u['pointsBalance']) as num?)?.toInt() ?? 0,
        'referral_code': refCode,
        'referred_by': u['referredBy'],
        'redeemed_vouchers': u['redeemedVouchers'] ?? <String>[],
      });
      return true;
    } catch (e) {
      debugPrint('âš ï¸ Failed to upsert user in Supabase: $e');
      return false;
    }
  }

  // ==================== VOUCHERS ====================

  static Future<List<Map<String, dynamic>>> getVouchers() async {
    try {
      final response = await client
          .from('vouchers')
          .select()
          .order('created_at', ascending: false);
      return (response as List).map((raw) {
        final m = Map<String, dynamic>.from(raw as Map);
        return {
          'id': m['id']?.toString() ?? '',
          'name': m['name']?.toString() ?? '',
          'discountPercent': (m['discount_percent'] as num?)?.toDouble() ?? 0.0,
          'isActive': m['is_active'] ?? true,
          'isPointExchange': m['is_point_exchange'] ?? false,
          'pointCost': (m['point_cost'] as num?)?.toInt() ?? 0,
          'ownerEmail': m['owner_email']?.toString(),
          'createdAt': m['created_at']?.toString() ?? DateTime.now().toIso8601String(),
        };
      }).toList();
    } catch (e) {
      debugPrint('âš ï¸ Failed to fetch vouchers from Supabase: $e');
      return [];
    }
  }

  static Future<bool> upsertVoucher(Map<String, dynamic> v) async {
    try {
      await client.from('vouchers').upsert({
        'id': v['id'],
        'name': v['name'],
        'discount_percent': (v['discountPercent'] as num?)?.toDouble() ?? 0.0,
        'is_active': v['isActive'] ?? true,
        'is_point_exchange': v['isPointExchange'] ?? false,
        'point_cost': (v['pointCost'] as num?)?.toInt() ?? 0,
        'owner_email': v['ownerEmail'],
        'created_at': v['createdAt'] ?? DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('âš ï¸ Failed to upsert voucher in Supabase: $e');
      return false;
    }
  }

  static Future<bool> deleteVoucher(String id) async {
    try {
      await client.from('vouchers').delete().eq('id', id);
      return true;
    } catch (e) {
      debugPrint('âš ï¸ Failed to delete voucher from Supabase: $e');
      return false;
    }
  }

  // ==================== REFERRAL SYSTEM ====================

  static Future<String> getOrCreateReferralCode(String email, String name) async {
    // Selalu cek data terbaru dari Supabase dulu agar tidak menimpa poin/saldo terbaru!
    final remote = await getUserByEmail(email);
    if (remote != null && (remote['referralCode']?.toString().isNotEmpty ?? false)) {
      await HiveDb.instance.usersBox.put(email, remote);
      return remote['referralCode'].toString();
    }

    final localRaw = HiveDb.instance.usersBox.get(email);
    Map<String, dynamic>? userMap;
    if (localRaw is Map) {
      userMap = Map<String, dynamic>.from(localRaw);
      final existing = userMap['referralCode']?.toString() ?? '';
      if (existing.isNotEmpty) {
        if (remote == null) {
          await upsertUser(userMap);
        }
        return existing;
      }
    }

    final code = generateReferralCode(name, email);
    if (userMap != null) {
      userMap['referralCode'] = code;
      await HiveDb.instance.usersBox.put(email, userMap);
      await upsertUser(userMap);
    }
    return code;
  }

  /// Klaim kode referral milik user lain lewat Supabase (100% tembus antar 2 HP berbeda)
  static Future<Map<String, dynamic>> claimReferralCode({
    required String code,
    required String claimerEmail,
  }) async {
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.isEmpty) {
      return {'success': false, 'message': 'Masukkan kode referral terlebih dahulu'};
    }

    try {
      // 1. Cari pemilik kode referral di Supabase
      final ownerRes = await client
          .from('app_users')
          .select()
          .eq('referral_code', cleanCode)
          .maybeSingle();

      if (ownerRes == null) {
        return {
          'success': false,
          'message': 'Kode referral "$cleanCode" tidak ditemukan di sistem.',
        };
      }

      final owner = _mapSupabaseUserToLocal(Map<String, dynamic>.from(ownerRes));
      final ownerEmail = owner['email']?.toString() ?? '';
      final ownerName = owner['name']?.toString() ?? 'Teman';

      if (ownerEmail == claimerEmail) {
        return {
          'success': false,
          'message': 'Tidak dapat menggunakan kode referral milik sendiri.',
        };
      }

      // 2. Cek apakah claimer sudah pernah klaim referral sebelumnya
      final existingClaim = await client
          .from('referral_claims')
          .select()
          .eq('claimer_email', claimerEmail)
          .maybeSingle();

      if (existingClaim != null) {
        return {
          'success': false,
          'message': 'Akun Anda sudah pernah menggunakan kode referral sebelumnya.',
        };
      }

      // 3. Catat klaim di Supabase
      final claimId = 'ref_${DateTime.now().millisecondsSinceEpoch}';
      await client.from('referral_claims').insert({
        'id': claimId,
        'referral_code': cleanCode,
        'owner_email': ownerEmail,
        'claimer_email': claimerEmail,
      });

      final nowIso = DateTime.now().toIso8601String();
      final shortStamp = DateTime.now().millisecondsSinceEpoch.toString().substring(8);

      // 4. Berikan Voucher Diskon 15% untuk Pemakai Kode (HP 2)
      final claimerVoucher = {
        'id': 'v_ref_c_$shortStamp',
        'name': 'PROMO REFERRAL 15% ($cleanCode)',
        'discountPercent': 15.0,
        'isActive': true,
        'isPointExchange': false,
        'pointCost': 0,
        'ownerEmail': claimerEmail,
        'createdAt': nowIso,
      };
      await upsertVoucher(claimerVoucher);
      await HiveDb.instance.vouchersBox.put(claimerVoucher['id'], claimerVoucher);

      final claimerLocal = HiveDb.instance.usersBox.get(claimerEmail);
      if (claimerLocal is Map) {
        final cMap = Map<String, dynamic>.from(claimerLocal);
        cMap['referredBy'] = cleanCode;
        final redeemed = List<String>.from(cMap['redeemedVouchers'] ?? []);
        redeemed.add(claimerVoucher['id'].toString());
        cMap['redeemedVouchers'] = redeemed;
        await HiveDb.instance.usersBox.put(claimerEmail, cMap);
        await upsertUser(cMap);
      }

      // 5. Berikan Reward untuk Pemilik Kode (HP 1): +50 Poin + Voucher 15%
      final ownerVoucher = {
        'id': 'v_ref_o_$shortStamp',
        'name': 'REWARD AJAK TEMAN 15%',
        'discountPercent': 15.0,
        'isActive': true,
        'isPointExchange': false,
        'pointCost': 0,
        'ownerEmail': ownerEmail,
        'createdAt': nowIso,
      };
      await upsertVoucher(ownerVoucher);
      await HiveDb.instance.vouchersBox.put(ownerVoucher['id'], ownerVoucher);

      final ownerRedeemed = List<String>.from(owner['redeemedVouchers'] ?? []);
      if (!ownerRedeemed.contains(ownerVoucher['id'].toString())) {
        ownerRedeemed.add(ownerVoucher['id'].toString());
      }
      final newOwnerPoints = ((owner['points'] as int?) ?? 0) + 50;
      owner['redeemedVouchers'] = ownerRedeemed;
      owner['points'] = newOwnerPoints;
      owner['pointsBalance'] = newOwnerPoints;
      await client
          .from('app_users')
          .update({
            'points': newOwnerPoints,
            'redeemed_vouchers': ownerRedeemed,
          })
          .eq('email', ownerEmail);
      await HiveDb.instance.usersBox.put(ownerEmail, owner);

      // 6. Kirim Notifikasi ke KEDUA PIHAK (Pemakai Kode & Pemilik Kode) lewat Supabase
      final nowDt = DateTime.now();
      final claimerNotif = NotificationModel(
        id: 'notif_ref_c_$shortStamp',
        title: 'ðŸŽ‰ Kode Referral Berhasil Diklaim!',
        body:
            'Selamat! Kamu memakai kode $cleanCode dari $ownerName dan mendapatkan hadiah: Voucher Diskon 15% (PROMO REFERRAL 15%). Langsung cek menu Voucher!',
        type: NotificationType.referralReward,
        orderId: cleanCode,
        isRead: false,
        createdAt: nowDt,
        recipient: claimerEmail,
      );
      final ownerNotif = NotificationModel(
        id: 'notif_ref_o_$shortStamp',
        title: 'ðŸŽ Kode Referralmu Digunakan!',
        body:
            '$claimerEmail baru saja memakai kode referralmu ($cleanCode)! Kamu mendapatkan hadiah: +50 Poin RC dan Voucher Diskon 15% (REWARD AJAK TEMAN 15%).',
        type: NotificationType.referralReward,
        orderId: cleanCode,
        isRead: false,
        createdAt: nowDt,
        recipient: ownerEmail,
      );

      await upsertNotification(claimerNotif);
      await upsertNotification(ownerNotif);
      await HiveDb.instance.notificationsBox
          .put(claimerNotif.id, claimerNotif.toMap());

      return {
        'success': true,
        'ownerName': ownerName,
        'reward': 'Voucher Diskon 15% (PROMO REFERRAL 15%)',
        'message':
            'Berhasil! Kode dari $ownerName valid. Kamu mendapatkan Voucher Diskon 15%!',
      };
    } catch (e) {
      debugPrint('âš ï¸ Referral claim error: $e');
      return {
        'success': false,
        'message': 'Gagal memverifikasi kode referral: $e',
      };
    }
  }

  // ==================== NOTIFICATIONS ====================

  static Future<List<NotificationModel>> getNotifications({
    String? recipient,
  }) async {
    try {
      var query = client.from('notifications').select();
      if (recipient != null && recipient.isNotEmpty) {
        query = query.or('recipient.eq.$recipient,recipient.eq.both');
      }
      final response = await query.order('created_at', ascending: false);
      return (response as List).map((raw) {
        final m = Map<String, dynamic>.from(raw as Map);
        return NotificationModel(
          id: m['id']?.toString() ?? '',
          title: m['title']?.toString() ?? '',
          body: m['body']?.toString() ?? '',
          type: NotificationType.values.firstWhere(
            (t) => t.name == m['type']?.toString(),
            orElse: () => NotificationType.newOrder,
          ),
          orderId: m['order_id']?.toString(),
          isRead: m['is_read'] as bool? ?? false,
          createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ??
              DateTime.now(),
          recipient: m['recipient']?.toString() ?? 'both',
        );
      }).toList();
    } catch (e) {
      debugPrint('âš ï¸ Failed to fetch notifications from Supabase: $e');
      return [];
    }
  }

  static Future<bool> upsertNotification(NotificationModel n) async {
    try {
      await client.from('notifications').upsert({
        'id': n.id,
        'title': n.title,
        'body': n.body,
        'type': n.type.name,
        'order_id': n.orderId,
        'is_read': n.isRead,
        'created_at': n.createdAt.toIso8601String(),
        'recipient': n.recipient,
      });
      return true;
    } catch (e) {
      debugPrint('âš ï¸ Failed to upsert notification in Supabase: $e');
      return false;
    }
  }

  // ==================== CHAT MESSAGES ====================

  static Map<String, dynamic> _messageToSupabase(ChatMessageModel m) {
    return {
      'id': m.id,
      'sender_email': m.senderEmail,
      'sender_name': m.senderName,
      'sender_role': m.senderRole,
      'message': m.message,
      'timestamp': m.timestamp.toIso8601String(),
      'receiver_email': m.receiverEmail,
      'image_url': m.imageUrl,
      'is_read': m.isRead,
    };
  }

  static ChatMessageModel _messageFromSupabase(Map<String, dynamic> m) {
    return ChatMessageModel(
      id: m['id']?.toString() ?? '',
      senderEmail: (m['sender_email'] ?? m['senderEmail'])?.toString() ?? '',
      senderName: (m['sender_name'] ?? m['senderName'])?.toString() ?? '',
      senderRole: (m['sender_role'] ?? m['senderRole'])?.toString() ?? 'user',
      message: (m['message'])?.toString() ?? '',
      timestamp: DateTime.tryParse((m['timestamp'] ?? m['created_at'])?.toString() ?? '') ?? DateTime.now(),
      receiverEmail: (m['receiver_email'] ?? m['receiverEmail'])?.toString(),
      imageUrl: (m['image_url'] ?? m['imageUrl'])?.toString(),
      isRead: (m['is_read'] ?? m['isRead']) == true,
    );
  }

  static Future<bool> upsertMessage(ChatMessageModel msg) async {
    try {
      await client.from('messages').upsert(_messageToSupabase(msg));
      return true;
    } catch (e) {
      debugPrint('⚠️ Failed to upsert message in Supabase: $e');
      return false;
    }
  }

  static Future<List<ChatMessageModel>> getMessagesForUser(String userEmail) async {
    try {
      // Fetch messages involving this user (as sender, or as receiver from admin).
      final response = await client
          .from('messages')
          .select()
          .or('sender_email.eq.$userEmail,receiver_email.eq.$userEmail')
          .order('timestamp', ascending: true);
      return (response as List)
          .map((e) => _messageFromSupabase(Map<String, dynamic>.from(e as Map)))
          .where((m) => m.id.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('⚠️ Failed to fetch messages from Supabase: $e');
      return [];
    }
  }

  static Future<List<ChatMessageModel>> getAllMessages() async {
    try {
      final response = await client
          .from('messages')
          .select()
          .order('timestamp', ascending: true);
      return (response as List)
          .map((e) => _messageFromSupabase(Map<String, dynamic>.from(e as Map)))
          .where((m) => m.id.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('⚠️ Failed to fetch all messages from Supabase: $e');
      return [];
    }
  }

  static Future<void> syncMessagesForUser(String userEmail) async {
    try {
      final remote = await getMessagesForUser(userEmail);
      for (final m in remote) {
        await HiveDb.instance.messagesBox.put(m.id, m.toMap());
      }
    } catch (e) {
      debugPrint('⚠️ syncMessagesForUser error: $e');
    }
  }

  static Future<void> syncAllMessages() async {
    try {
      final remote = await getAllMessages();
      for (final m in remote) {
        await HiveDb.instance.messagesBox.put(m.id, m.toMap());
      }
    } catch (e) {
      debugPrint('⚠️ syncAllMessages error: $e');
    }
  }

  static Future<void> syncMessagesForActiveSession() async {
    try {
      final session = HiveDb.instance.getUserSession();
      final role = session?['role']?.toString() ?? 'user';
      final email = session?['email']?.toString() ?? '';
      if (role == 'admin') {
        await syncAllMessages();
      } else if (email.isNotEmpty) {
        await syncMessagesForUser(email);
      }
    } catch (e) {
      debugPrint('⚠️ syncMessagesForActiveSession error: $e');
    }
  }

  // ==================== SEED & SYNC ====================

  /// Pull latest products from Supabase into local Hive.
  /// Supabase is treated as source of truth for the product catalog.
  static Future<void> syncProductsFromRemote() async {
    try {
      final remoteProducts = await getAllProducts();
      if (remoteProducts.isEmpty) {
        // Could be empty catalog or a fetch error (getAllProducts returns []).
        // Don't wipe local cache blindly.
        return;
      }
      final box = HiveDb.instance.productsBox;
      await box.clear();
      for (final prod in remoteProducts) {
        await box.put(prod.id, prod);
      }
    } catch (e) {
      debugPrint('?? syncProductsFromRemote error: $e');
    }
  }

  /// Pull latest orders from Supabase into local Hive (merge).
  static Future<void> syncOrdersFromRemote() async {
    try {
      final remoteOrders = await getOrders();
      for (final rOrd in remoteOrders) {
        await HiveDb.instance.ordersBox.put(rOrd.id, rOrd);
      }
    } catch (e) {
      debugPrint('âš ï¸ syncOrdersFromRemote error: $e');
    }
  }

  /// Pull notifications for active user/admin from Supabase.
  static Future<void> syncNotificationsForActiveUser() async {
    try {
      final session = HiveDb.instance.getUserSession();
      final email = session?['email']?.toString();
      final role = session?['role']?.toString() ?? 'user';
      final targets = <String?>{
        if (role == 'admin') 'admin',
        if (role != 'admin') email,
        if (role != 'admin') 'user', // legacy
        'both',
      };
      for (final target in targets) {
        if (target == null || target.isEmpty) continue;
        final remoteNotifs = await getNotifications(recipient: target);
        for (final rn in remoteNotifs) {
          await HiveDb.instance.notificationsBox.put(rn.id, rn.toMap());
        }
      }
    } catch (e) {
      debugPrint('âš ï¸ syncNotificationsForActiveUser error: $e');
    }
  }

  /// Convenience refresh used by screens after important actions.
  static Future<void> syncAllForActiveSession() async {
    await syncProductsFromRemote();
    await syncOrdersFromRemote();
    await syncNotificationsForActiveUser();
    await syncMessagesForActiveSession();
  }

  /// Sinkronisasi otomatis: Jika Supabase masih kosong, upload data dari Hive ke Supabase.
  /// Jika Supabase sudah ada data, download dan update cache lokal Hive.
  static Future<void> syncWithHive() async {
    try {
      debugPrint('ðŸ”„ Checking Supabase & Hive synchronization...');
      final remoteCats = await getCategories();

      // 1. Sync Categories
      if (remoteCats.isEmpty) {
        // Upload local categories to Supabase
        final localCats = HiveDb.instance.getCategories();
        if (localCats.isNotEmpty) {
          debugPrint('ðŸ“¤ Seeding ${localCats.length} categories to Supabase...');
          for (final cat in localCats) {
            await client.from('categories').upsert(cat.toSupabaseMap());
          }
        }
      } else {
        // Update local Hive with Supabase categories
        for (final cat in remoteCats) {
          await HiveDb.instance.categoriesBox.put(cat.id, cat);
        }
      }

      // 2. Sync Products (Supabase is source of truth)
      final remoteProducts = await getAllProducts();
      if (remoteProducts.isNotEmpty) {
        // Replace local cache with remote products to avoid stale/demo items.
        await HiveDb.instance.productsBox.clear();
        for (final prod in remoteProducts) {
          await HiveDb.instance.productsBox.put(prod.id, prod);
        }
      } else {
        // Remote empty: keep local cache as-is (do not auto-seed demo data to Supabase).
        debugPrint('?? Supabase products empty; skipping product seed upload.');
      }

      // 3. Sync Orders (Two-way merge: push seeded/local orders to Supabase & pull remote orders)
      final remoteOrders = await getOrders();
      final remoteOrderIds = remoteOrders.map((o) => o.id).toSet();
      final localOrders = HiveDb.instance.getOrders();

      for (final ord in localOrders) {
        if (!remoteOrderIds.contains(ord.id)) {
          await upsertOrder(ord);
        }
      }

      for (final rOrd in remoteOrders) {
        if (!HiveDb.instance.ordersBox.containsKey(rOrd.id)) {
          await HiveDb.instance.ordersBox.put(rOrd.id, rOrd);
        }
      }

      // 4. Sync Complaints (Two-way merge)
      final remoteComplaints = await getComplaints();
      final remoteComplaintIds = remoteComplaints.map((c) => c['id'].toString()).toSet();
      final localComplaints = HiveDb.instance.getComplaints();

      for (final comp in localComplaints) {
        if (!remoteComplaintIds.contains(comp['id'].toString())) {
          await upsertComplaint(comp);
        }
      }

      for (final rComp in remoteComplaints) {
        await HiveDb.instance.complaintsBox.put(rComp['id'], rComp);
      }

      // 5. Sync Users (app_users)
      final remoteUsers = await getUsers();
      final remoteUserEmails = remoteUsers.map((u) => u['email'].toString()).toSet();
      for (final key in HiveDb.instance.usersBox.keys) {
        final raw = HiveDb.instance.usersBox.get(key);
        if (raw is Map && raw['email'] != null) {
          final email = raw['email'].toString();
          if (!remoteUserEmails.contains(email)) {
            await upsertUser(Map<String, dynamic>.from(raw));
          }
        }
      }
      for (final rUser in remoteUsers) {
        await HiveDb.instance.usersBox.put(rUser['email'], rUser);
      }

      // 6. Sync Vouchers
      final remoteVouchers = await getVouchers();
      final remoteVoucherIds = remoteVouchers.map((v) => v['id'].toString()).toSet();
      for (final v in HiveDb.instance.getVouchers()) {
        if (!remoteVoucherIds.contains(v['id'].toString())) {
          await upsertVoucher(v);
        }
      }
      for (final rV in remoteVouchers) {
        await HiveDb.instance.vouchersBox.put(rV['id'], rV);
      }

      // 7. Sync Notifications
      final activeEmail =
          HiveDb.instance.getUserSession()?['email']?.toString();
      final remoteNotifs = await getNotifications(recipient: activeEmail);
      for (final rn in remoteNotifs) {
        await HiveDb.instance.notificationsBox.put(rn.id, rn.toMap());
      }

      debugPrint('âœ… Supabase & Hive sync completed successfully!');
    } catch (e) {
      debugPrint('âš ï¸ Error during syncWithHive: $e');
    }
  }
}
