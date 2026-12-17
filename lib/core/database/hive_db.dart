import 'package:hive_flutter/hive_flutter.dart';
import '../models/notification_model.dart';
import '../services/supabase_service.dart';
import '../../features/home/domain/models/cart_model.dart';
import '../../features/home/domain/models/order_model.dart';
import '../../features/home/domain/models/product_model.dart';
import '../../features/home/domain/models/category_model.dart';
import '../../features/home/domain/models/chat_message_model.dart';
import 'adapters/product_model_adapter.dart';
import 'adapters/cart_item_model_adapter.dart';
import 'adapters/order_model_adapter.dart';
import 'adapters/category_model_adapter.dart';
import 'adapters/chat_message_model_adapter.dart';

// Conversation types for filtering
enum ConversationType { private, order }

class ConversationInfo {
  final String email;
  final ConversationType type;

  ConversationInfo({required this.email, required this.type});
}

class HiveDb {
  HiveDb._();

  static final HiveDb instance = HiveDb._();

  static const String _cartBoxName = 'cart_box';
  static const String _ordersBoxName = 'orders_box';
  static const String _authBoxName = 'auth_box';
  static const String _usersBoxName = 'users_box';
  static const String _productsBoxName = 'products_box';
  static const String _categoriesBoxName = 'categories_box';
  static const String _messagesBoxName = 'messages_box';
  static const String _walletBoxName = 'wallet_box';
  static const String _complaintsBoxName = 'complaints_box';
  static const String _vouchersBoxName = 'vouchers_box';
  static const String _reviewsBoxName = 'reviews_box';
  static const String _notificationsBoxName = 'notifications_box';

  static const int _dbVersion = 11;
  static const String _versionKey = 'db_version';

  Box<CartItemModel>? _cartBox;
  Box<OrderModel>? _ordersBox;
  Box? _authBox;
  Box? _usersBox;
  Box? _productsBox;
  Box? _categoriesBox;
  Box? _messagesBox;
  Box? _walletBox;
  Box? _complaintsBox;
  Box? _vouchersBox;
  Box? _reviewsBox;
  Box? _notificationsBox;

  Box<CartItemModel> get cartBox {
    if (_cartBox == null || !_cartBox!.isOpen) {
      throw Exception('Cart box not initialized');
    }
    return _cartBox!;
  }

  Box<OrderModel> get ordersBox {
    if (_ordersBox == null || !_ordersBox!.isOpen) {
      throw Exception('Orders box not initialized');
    }
    return _ordersBox!;
  }

  Box get authBox {
    if (_authBox == null || !_authBox!.isOpen) {
      throw Exception('Auth box not initialized');
    }
    return _authBox!;
  }

  Box get usersBox {
    if (_usersBox == null || !_usersBox!.isOpen) {
      throw Exception('Users box not initialized');
    }
    return _usersBox!;
  }

  Box get productsBox {
    if (_productsBox == null || !_productsBox!.isOpen) {
      throw Exception('Products box not initialized');
    }
    return _productsBox!;
  }

  Box get categoriesBox {
    if (_categoriesBox == null || !_categoriesBox!.isOpen) {
      throw Exception('Categories box not initialized');
    }
    return _categoriesBox!;
  }

  Box get messagesBox {
    if (_messagesBox == null || !_messagesBox!.isOpen) {
      throw Exception('Messages box not initialized');
    }
    return _messagesBox!;
  }

  Box get walletBox {
    if (_walletBox == null || !_walletBox!.isOpen) {
      throw Exception('Wallet box not initialized');
    }
    return _walletBox!;
  }

  Box get complaintsBox {
    if (_complaintsBox == null || !_complaintsBox!.isOpen) {
      throw Exception('Complaints box not initialized');
    }
    return _complaintsBox!;
  }

  Box get vouchersBox {
    if (_vouchersBox == null || !_vouchersBox!.isOpen) {
      throw Exception('Vouchers box not initialized');
    }
    return _vouchersBox!;
  }

  Box get reviewsBox {
    if (_reviewsBox == null || !_reviewsBox!.isOpen) {
      throw Exception('Reviews box not initialized');
    }
    return _reviewsBox!;
  }

  Box get notificationsBox {
    if (_notificationsBox == null || !_notificationsBox!.isOpen) {
      throw Exception('Notifications box not initialized');
    }
    return _notificationsBox!;
  }

  Future<void> init() async {
    await Hive.initFlutter();

    Hive.registerAdapter(ProductModelAdapter());
    Hive.registerAdapter(BannerModelAdapter());
    Hive.registerAdapter(CartItemModelAdapter());
    Hive.registerAdapter(OrderModelAdapter());
    Hive.registerAdapter(CategoryModelAdapter());
    Hive.registerAdapter(ChatMessageModelAdapter());

    await _checkAndMigrate();

    _cartBox = await Hive.openBox<CartItemModel>(_cartBoxName);
    _ordersBox = await Hive.openBox<OrderModel>(_ordersBoxName);
    _authBox = await Hive.openBox(_authBoxName);
    _usersBox = await Hive.openBox(_usersBoxName);
    _productsBox = await Hive.openBox(_productsBoxName);
    _categoriesBox = await Hive.openBox(_categoriesBoxName);
    _messagesBox = await Hive.openBox(_messagesBoxName);
    _walletBox = await Hive.openBox(_walletBoxName);
    _complaintsBox = await Hive.openBox(_complaintsBoxName);
    _vouchersBox = await Hive.openBox(_vouchersBoxName);
    _reviewsBox = await Hive.openBox(_reviewsBoxName);
    _notificationsBox = await Hive.openBox(_notificationsBoxName);

    await _seedAdminUser();
    await _seedCategories();
    // Products are sourced from Supabase (Hive is cache only).
    // await _seedProducts();
    // Demo data disabled to avoid leaking/sample data on real installs.
    // await _seedDemoData();
  }

  Future<void> _checkAndMigrate() async {
    final versionBox = await Hive.openBox('_version_box');
    final storedVersion = versionBox.get(_versionKey) as int? ?? 0;

    if (storedVersion < _dbVersion) {
      for (final name in [
        _cartBoxName,
        _ordersBoxName,
        _authBoxName,
        _usersBoxName,
        _productsBoxName,
        _categoriesBoxName,
        _messagesBoxName,
        _walletBoxName,
        _complaintsBoxName,
        _vouchersBoxName,
        _reviewsBoxName,
        _notificationsBoxName,
      ]) {
        if (Hive.isBoxOpen(name)) {
          await Hive.box(name).close();
        }
        await Hive.deleteBoxFromDisk(name);
      }
      await versionBox.put(_versionKey, _dbVersion);
    }
    await versionBox.close();
  }

  Future<void> _seedAdminUser() async {
    if (!usersBox.containsKey('admin@admin.com')) {
      await usersBox.put('admin@admin.com', {
        'id': 'admin_001',
        'name': 'Admin',
        'email': 'admin@admin.com',
        'password': 'admin123',
        'role': 'admin',
        'isActive': true,
        'walletBalance': 0.0,
      });
    }
  }

  Future<void> _seedCategories() async {
    if (categoriesBox.length > 0) return;

    final categories = [
      {'id': 'cat_1', 'name': 'T-Shirt', 'iconPath': 'tshirt'},
      {'id': 'cat_2', 'name': 'Celana', 'iconPath': 'pants'},
      {'id': 'cat_3', 'name': 'Kemeja', 'iconPath': 'shirt'},
      {'id': 'cat_4', 'name': 'Hoodie', 'iconPath': 'hoodie'},
      {'id': 'cat_5', 'name': 'Topi', 'iconPath': 'accessories'},
    ];

    for (final cat in categories) {
      await categoriesBox.put(
        cat['id'],
        CategoryModel.fromMap(cat),
      );
    }
  }

  Future<void> _seedProducts() async {
    if (productsBox.length > 0) return;

    final products = [
      {
        'id': 'prod_1',
        'name': 'Republik Casual T Shirt',
        'price': 149000,
        'rating': 0,
        'reviewCount': 0,
        'images': ['assets/images/products/T Shirt.png'],
        'category': 'T-Shirt',
        'isFavorite': false,
        'isActive': true,
        'description': 'T-shirt katun premium dengan bahan lembut dan nyaman dipakai sehari-hari.',
        'availableSizes': ['S', 'M', 'L', 'XL'],
        'stockPerSize': {'S': 50, 'M': 50, 'L': 50, 'XL': 50},
        'weight': 200,
      },
      {
        'id': 'prod_2',
        'name': 'Republik Casual Celana',
        'price': 279000,
        'rating': 0,
        'reviewCount': 0,
        'images': ['assets/images/products/Celana.png'],
        'category': 'Celana',
        'isFavorite': false,
        'isActive': true,
        'description': 'Celana chino slim fit yang nyaman dan cocok untuk berbagai acara.',
        'availableSizes': ['M', 'L', 'XL'],
        'stockPerSize': {'M': 25, 'L': 25, 'XL': 25},
        'weight': 400,
      },
      {
        'id': 'prod_3',
        'name': 'Republik Casual Kemeja',
        'price': 249000,
        'rating': 0,
        'reviewCount': 0,
        'images': ['assets/images/products/Kemeja.png'],
        'category': 'Kemeja',
        'isFavorite': false,
        'isActive': true,
        'description': 'Kemeja Oxford slim fit dengan potongan modern dan rapi.',
        'availableSizes': ['M', 'L', 'XL'],
        'stockPerSize': {'M': 35, 'L': 35, 'XL': 35},
        'weight': 250,
      },
      {
        'id': 'prod_4',
        'name': 'Republik Casual Hoodie',
        'price': 329000,
        'rating': 0,
        'reviewCount': 0,
        'images': ['assets/images/products/Hoodie.png'],
        'category': 'Hoodie',
        'isFavorite': false,
        'isActive': true,
        'description': 'Hoodie premium dengan bahan cotton fleece yang hangat dan nyaman.',
        'availableSizes': ['S', 'M', 'L', 'XL'],
        'stockPerSize': {'S': 30, 'M': 30, 'L': 30, 'XL': 30},
        'weight': 500,
      },
      {
        'id': 'prod_5',
        'name': 'Republik Casual Topi',
        'price': 99000,
        'rating': 0,
        'reviewCount': 0,
        'images': ['assets/images/products/Topi.png'],
        'category': 'Topi',
        'isFavorite': false,
        'isActive': true,
        'description': 'Topi casual stylish untuk melengkapi gaya sehari-hari.',
        'availableSizes': ['One Size'],
        'stockPerSize': {'One Size': 50},
        'weight': 100,
      },
    ];

    for (final product in products) {
      await productsBox.put(
        product['id'],
        ProductModel.fromMap(product),
      );
    }
  }

  Future<void> _seedDemoData() async {
    // 1. Seed Demo Customer Accounts
    if (!usersBox.containsKey('dean@user.com')) {
      await usersBox.put('dean@user.com', {
        'id': 'user_demo_1',
        'name': 'Dean Pratama',
        'email': 'dean@user.com',
        'password': 'user123',
        'role': 'user',
        'isActive': true,
        'isEmailVerified': true,
        'isPhoneVerified': true,
        'address': 'Jl. Sudirman No. 45, Jakarta Selatan',
        'phone': '081234567890',
        'province': 'DKI Jakarta',
        'city': 'Jakarta Selatan',
        'walletBalance': 500000.0,
        'points': 150,
        'redeemedVouchers': <String>[],
      });
    }

    if (!usersBox.containsKey('siti@user.com')) {
      await usersBox.put('siti@user.com', {
        'id': 'user_demo_2',
        'name': 'Siti Rahma',
        'email': 'siti@user.com',
        'password': 'user123',
        'role': 'user',
        'isActive': true,
        'isEmailVerified': true,
        'isPhoneVerified': true,
        'address': 'Jl. Dago No. 12, Bandung',
        'phone': '081398765432',
        'province': 'Jawa Barat',
        'city': 'Bandung',
        'walletBalance': 250000.0,
        'points': 80,
        'redeemedVouchers': <String>[],
      });
    }

    // 2. Seed Vouchers
    if (!vouchersBox.containsKey('seed_v_1')) {
      final nowStr = DateTime.now().toIso8601String();
      await vouchersBox.put('seed_v_1', {
        'id': 'seed_v_1',
        'name': 'RCWEEKEND15',
        'discountPercent': 15.0,
        'isActive': true,
        'isPointExchange': false,
        'createdAt': nowStr,
      });
      await vouchersBox.put('seed_v_2', {
        'id': 'seed_v_2',
        'name': 'STREETWEAR20',
        'discountPercent': 20.0,
        'isActive': true,
        'isPointExchange': true,
        'pointCost': 50,
        'createdAt': nowStr,
      });
      await vouchersBox.put('seed_v_3', {
        'id': 'seed_v_3',
        'name': 'NEWMEMBER10',
        'discountPercent': 10.0,
        'isActive': true,
        'isPointExchange': false,
        'createdAt': nowStr,
      });
    }

    // 3. Seed Demo Orders across statuses (Delivered + Active Warranty, Shipped with QR, Processing, Unverified)
    final existingOrd1 = ordersBox.get('seed_ord_1');
    final needsOrderSeed = !ordersBox.containsKey('seed_ord_1') ||
        (existingOrd1 != null &&
            (existingOrd1.userId == 'dean@user.com' ||
                existingOrd1.paymentMethod == PaymentMethod.qris));
    if (needsOrderSeed) {
      final now = DateTime.now();
      final p1 = productsBox.get('prod_1') as ProductModel?;
      final p2 = productsBox.get('prod_2') as ProductModel?;
      final p3 = productsBox.get('prod_3') as ProductModel?;
      final p4 = productsBox.get('prod_4') as ProductModel?;
      final p5 = productsBox.get('prod_5') as ProductModel?;

      if (p1 != null && p2 != null && p3 != null && p4 != null && p5 != null) {
        final demoOrders = [
          OrderModel(
            id: 'seed_ord_1',
            orderNumber: 'RC-DEMO-101',
            userId: 'user_demo_1',
            userName: 'Dean Pratama',
            userAddress: 'Jl. Sudirman No. 45, Jakarta Selatan',
            userPhone: '081234567890',
            items: [p4, p5],
            totalPrice: p4.price + p5.price + 15000,
            shippingCost: 15000,
            actualShippingCost: 15000,
            status: OrderStatus.delivered,
            paymentMethod: PaymentMethod.wallet,
            orderDate: now.subtract(const Duration(days: 3)),
            paymentDate: now.subtract(const Duration(days: 3)),
            shippedDate: now.subtract(const Duration(days: 2)),
            deliveredDate: now.subtract(const Duration(days: 1)),
            courier: 'JNE',
            courierService: 'REG',
            estimatedDelivery: '2-3 Hari',
            trackingNumber: 'RC-TRK-DEMO101',
            qrToken: 'RC-RC-DEMO-101-VERIF101A',
            manualCode: 'VERIF-101A',
            isVerified: true,
            verifiedAt: now.subtract(const Duration(days: 1)),
            warrantyExpiresAt: now.add(const Duration(days: 6)),
          ),
          OrderModel(
            id: 'seed_ord_2',
            orderNumber: 'RC-DEMO-102',
            userId: 'user_demo_1',
            userName: 'Dean Pratama',
            userAddress: 'Jl. Sudirman No. 45, Jakarta Selatan',
            userPhone: '081234567890',
            items: [p1, p2],
            totalPrice: p1.price + p2.price + 15000,
            shippingCost: 15000,
            actualShippingCost: 15000,
            status: OrderStatus.shipped,
            paymentMethod: PaymentMethod.wallet,
            orderDate: now.subtract(const Duration(days: 2)),
            paymentDate: now.subtract(const Duration(days: 2)),
            shippedDate: now.subtract(const Duration(days: 1)),
            courier: 'J&T Express',
            courierService: 'EZ',
            estimatedDelivery: '1-2 Hari',
            trackingNumber: 'RC-TRK-DEMO102',
            qrToken: 'RC-RC-DEMO-102-VERIF102B',
            manualCode: 'VERIF-102B',
            isVerified: false,
          ),
          OrderModel(
            id: 'seed_ord_3',
            orderNumber: 'RC-DEMO-103',
            userId: 'user_demo_2',
            userName: 'Siti Rahma',
            userAddress: 'Jl. Dago No. 12, Bandung',
            userPhone: '081398765432',
            items: [p3],
            totalPrice: p3.price + 15000,
            shippingCost: 15000,
            actualShippingCost: 15000,
            status: OrderStatus.delivered,
            paymentMethod: PaymentMethod.cod,
            orderDate: now.subtract(const Duration(days: 5)),
            paymentDate: now.subtract(const Duration(days: 3)),
            shippedDate: now.subtract(const Duration(days: 4)),
            deliveredDate: now.subtract(const Duration(days: 3)),
            courier: 'SiCepat',
            courierService: 'REG',
            estimatedDelivery: '2-3 Hari',
            trackingNumber: 'RC-TRK-DEMO103',
            qrToken: 'RC-RC-DEMO-103-VERIF103C',
            manualCode: 'VERIF-103C',
            isVerified: true,
            verifiedAt: now.subtract(const Duration(days: 3)),
            warrantyExpiresAt: now.add(const Duration(days: 4)),
          ),
          OrderModel(
            id: 'seed_ord_4',
            orderNumber: 'RC-DEMO-104',
            userId: 'user_demo_2',
            userName: 'Siti Rahma',
            userAddress: 'Jl. Dago No. 12, Bandung',
            userPhone: '081398765432',
            items: [p1],
            totalPrice: p1.price + 15000,
            shippingCost: 15000,
            actualShippingCost: 15000,
            status: OrderStatus.processing,
            paymentMethod: PaymentMethod.wallet,
            orderDate: now.subtract(const Duration(hours: 10)),
            paymentDate: now.subtract(const Duration(hours: 9)),
            courier: 'JNE',
            courierService: 'REG',
            estimatedDelivery: '2-3 Hari',
            qrToken: 'RC-RC-DEMO-104-VERIF104D',
            manualCode: 'VERIF-104D',
          ),
          OrderModel(
            id: 'seed_ord_5',
            orderNumber: 'RC-DEMO-105',
            userId: 'user_demo_1',
            userName: 'Dean Pratama',
            userAddress: 'Jl. Sudirman No. 45, Jakarta Selatan',
            userPhone: '081234567890',
            items: [p5],
            totalPrice: p5.price + 15000,
            shippingCost: 15000,
            actualShippingCost: 15000,
            status: OrderStatus.delivered,
            paymentMethod: PaymentMethod.cod,
            orderDate: now.subtract(const Duration(days: 6)),
            paymentDate: now.subtract(const Duration(days: 4)),
            shippedDate: now.subtract(const Duration(days: 5)),
            deliveredDate: now.subtract(const Duration(days: 4)),
            courier: 'JNE',
            courierService: 'REG',
            estimatedDelivery: '2-3 Hari',
            trackingNumber: 'RC-TRK-DEMO105',
            qrToken: 'RC-RC-DEMO-105-VERIF105E',
            manualCode: 'VERIF-105E',
            isVerified: false,
            verifiedAt: now.subtract(const Duration(days: 4)),
            warrantyExpiresAt: null,
          ),
        ];

        for (final ord in demoOrders) {
          await ordersBox.put(ord.id, ord);
        }
      }
    }

    // Seed pesanan demo untuk akun user yang sedang aktif login jika belum punya order
    final activeSession = getUserSession();
    if (activeSession != null && activeSession['role'] != 'admin') {
      final activeId = activeSession['id']?.toString() ?? '';
      final activeName = activeSession['name']?.toString() ?? 'Customer';
      final activeAddress =
          activeSession['address']?.toString() ?? 'Jakarta, Indonesia';
      final activePhone =
          activeSession['phone']?.toString() ?? '081234567890';
      if (activeId.isNotEmpty &&
          ordersBox.values.where((o) => o.userId == activeId).isEmpty) {
        final now = DateTime.now();
        final p1 = productsBox.get('prod_1') as ProductModel?;
        final p4 = productsBox.get('prod_4') as ProductModel?;
        if (p1 != null && p4 != null) {
          await ordersBox.put(
            'seed_active_${activeId}_1',
            OrderModel(
              id: 'seed_active_${activeId}_1',
              orderNumber: 'RC-MY-101',
              userId: activeId,
              userName: activeName,
              userAddress: activeAddress,
              userPhone: activePhone,
              items: [p4],
              totalPrice: p4.price + 15000,
              shippingCost: 15000,
              actualShippingCost: 15000,
              status: OrderStatus.delivered,
              paymentMethod: PaymentMethod.wallet,
              orderDate: now.subtract(const Duration(days: 2)),
              paymentDate: now.subtract(const Duration(days: 2)),
              shippedDate: now.subtract(const Duration(days: 1)),
              deliveredDate: now.subtract(const Duration(hours: 12)),
              courier: 'JNE',
              courierService: 'REG',
              estimatedDelivery: '2-3 Hari',
              trackingNumber: 'RC-TRK-MY101',
              qrToken: 'RC-RC-MY-101-VERIFMY01',
              manualCode: 'VERIF-MY01',
              isVerified: true,
              verifiedAt: now.subtract(const Duration(hours: 12)),
              warrantyExpiresAt: now.add(const Duration(days: 6)),
            ),
          );
          await ordersBox.put(
            'seed_active_${activeId}_2',
            OrderModel(
              id: 'seed_active_${activeId}_2',
              orderNumber: 'RC-MY-102',
              userId: activeId,
              userName: activeName,
              userAddress: activeAddress,
              userPhone: activePhone,
              items: [p1],
              totalPrice: p1.price + 15000,
              shippingCost: 15000,
              actualShippingCost: 15000,
              status: OrderStatus.shipped,
              paymentMethod: PaymentMethod.wallet,
              orderDate: now.subtract(const Duration(days: 1)),
              paymentDate: now.subtract(const Duration(days: 1)),
              shippedDate: now.subtract(const Duration(hours: 5)),
              courier: 'J&T Express',
              courierService: 'EZ',
              estimatedDelivery: '1-2 Hari',
              trackingNumber: 'RC-TRK-MY102',
              qrToken: 'RC-RC-MY-102-VERIFMY02',
              manualCode: 'VERIF-MY02',
              isVerified: false,
            ),
          );
        }
      }
    }

    // 4. Seed Sample Complaint with AI Auto-Triage
    if (!complaintsBox.containsKey('seed_comp_1')) {
      await complaintsBox.put('seed_comp_1', {
        'id': 'seed_comp_1',
        'orderId': 'seed_ord_3',
        'orderNumber': 'RC-DEMO-103',
        'orderTotal': 264000.0,
        'userEmail': 'siti@user.com',
        'userName': 'Siti Rahma',
        'description': 'Jahitan di bagian kerah kemeja sedikit lepas dan ada noda kecil di lengan kanan.',
        'photos': <String>[],
        'aiTriage': {
          'recommendation': 'Layak Disetujui',
          'confidence': 88,
          'summary': 'Foto menunjukkan ketidaksesuaian jahitan pada kerah dan noda kain yang sesuai dengan deskripsi keluhan pembeli.',
        },
        'status': 'pending',
        'refundAmount': 264000.0 * 0.3,
        'createdAt': DateTime.now().subtract(const Duration(hours: 5)).toIso8601String(),
        'resolvedAt': null,
      });
    }

    // 5. Seed Sample Product Reviews
    if (!reviewsBox.containsKey('seed_rev_1')) {
      await reviewsBox.put('seed_rev_1', {
        'id': 'seed_rev_1',
        'orderId': 'seed_ord_1',
        'productId': 'prod_4',
        'productName': 'Republik Casual Hoodie',
        'userEmail': 'dean@user.com',
        'userName': 'Dean Pratama',
        'rating': 5,
        'comment': 'Bahannya tebal dan adem, pas banget dipakai malam hari. Pengiriman juga cepat!',
        'createdAt': DateTime.now().subtract(const Duration(hours: 18)).toIso8601String(),
      });
      await reviewsBox.put('seed_rev_2', {
        'id': 'seed_rev_2',
        'orderId': 'seed_ord_3',
        'productId': 'prod_3',
        'productName': 'Republik Casual Kemeja',
        'userEmail': 'siti@user.com',
        'userName': 'Siti Rahma',
        'rating': 4,
        'comment': 'Potongan slim fit-nya rapi, nyaman dipakai kerja atau kuliah.',
        'createdAt': DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
      });
    }
  }

  Future<void> close() async {
    await _cartBox?.close();
    await _ordersBox?.close();
    await _authBox?.close();
    await _usersBox?.close();
    await _productsBox?.close();
    await _categoriesBox?.close();
    await _messagesBox?.close();
    await _walletBox?.close();
    await _complaintsBox?.close();
    await _vouchersBox?.close();
    await _reviewsBox?.close();
  }

  // ===== AUTH =====

  Future<Map<String, dynamic>> registerUser({
    required String name,
    required String email,
    required String password,
    String address = '',
    String phone = '',
    String province = '',
    String city = '',
  }) async {
    if (usersBox.containsKey(email)) {
      return {'success': false, 'message': 'Email sudah terdaftar'};
    }

    final user = {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'name': name,
      'email': email,
      'password': password,
      'role': 'user',
      'isActive': true,
      'address': address,
      'province': province,
      'city': city,
      'phone': phone,
      'isEmailVerified': false,
      'isPhoneVerified': false,
      'voucher': 20000,
      'walletBalance': 0.0,
      'points': 0,
      'pointsBalance': 0,
      'referralCode': SupabaseService.generateReferralCode(name, email),
      'redeemedVouchers': [],
    };

    final existingRemote = await SupabaseService.getUserByEmail(email);
    if (existingRemote != null) {
      return {'success': false, 'message': 'Email sudah terdaftar'};
    }

    await usersBox.put(email, user);
    await SupabaseService.upsertUser(user);
    return {'success': true, 'message': 'Registrasi berhasil', 'user': user};
  }

  Future<Map<String, dynamic>> loginUser({
    required String email,
    required String password,
  }) async {
    final remoteUser = await SupabaseService.getUserByEmail(email);
    if (remoteUser != null) {
      await usersBox.put(email, remoteUser);
    }

    final stored = usersBox.get(email);
    if (stored == null) {
      return {'success': false, 'message': 'Email tidak terdaftar'};
    }
    if (stored is! Map) {
      return {'success': false, 'message': 'Data pengguna tidak valid'};
    }

    final user = Map<String, dynamic>.from(stored);
    if (user['isActive'] == false) {
      return {'success': false, 'message': 'Akun telah dinonaktifkan'};
    }
    if (user['password'] != password) {
      return {'success': false, 'message': 'Password salah'};
    }

    return {
      'success': true,
      'message': 'Login berhasil',
      'user': {
        'id': user['id'],
        'name': user['name'],
        'email': user['email'],
        'role': user['role'],
        'isLoggedIn': true,
      },
    };
  }

  Future<Map<String, dynamic>> loginAdmin({
    required String email,
    required String password,
  }) async {
    final result = await loginUser(email: email, password: password);
    if (result['success'] != true) return result;

    final user = result['user'] as Map<String, dynamic>;
    if (user['role'] != 'admin') {
      return {'success': false, 'message': 'Akun ini bukan admin'};
    }

    return result;
  }

  Map<String, dynamic>? getUserSession() {
    final id = _authBox?.get('user_id');
    final name = _authBox?.get('user_name');
    final email = _authBox?.get('user_email');
    final role = _authBox?.get('user_role');
    final isLoggedIn = _authBox?.get('is_logged_in') ?? false;

    if (isLoggedIn == true && id != null && email != null) {
      return {
        'id': id,
        'name': name ?? (email as String).split('@').first,
        'email': email,
        'role': role ?? 'user',
        'isLoggedIn': true,
      };
    }
    return null;
  }

  Future<void> saveUserSession(Map<String, dynamic> user) async {
    await _authBox!.put('user_id', user['id']);
    await _authBox!.put('user_name', user['name']);
    await _authBox!.put('user_email', user['email']);
    await _authBox!.put('user_role', user['role'] ?? 'user');
    await _authBox!.put('is_logged_in', true);
  }

  Future<void> clearUserSession() async {
    // Clear auth/session only here. Data cache clearing is handled explicitly
    // by logout flow to avoid wiping shared catalogs unintentionally.
    await _authBox!.clear();
  }

  /// Clear user-scoped local caches on logout to prevent cross-account leakage.
  Future<void> clearUserScopedCachesOnLogout() async {
    try {
      await cartBox.clear();
    } catch (_) {}
    try {
      await notificationsBox.clear();
    } catch (_) {}
    // Reset product favorite flags (favorites were stored globally on product records).
    try {
      for (final key in productsBox.keys) {
        final p = productsBox.get(key);
        if (p is ProductModel && p.isFavorite) {
          await productsBox.put(key, p.copyWith(isFavorite: false));
        }
      }
    } catch (_) {}
  }

  String? getAvatarPath() {
    final path = _authBox?.get('avatar_path') as String?;
    return (path != null && path.isNotEmpty) ? path : null;
  }

  Future<void> saveAvatarPath(String path) async {
    await _authBox!.put('avatar_path', path);
  }

  Future<void> removeAvatarPath() async {
    await _authBox!.delete('avatar_path');
  }

  String getLanguage() {
    return _authBox?.get('language') as String? ?? 'en';
  }

  Future<void> saveLanguage(String langCode) async {
    await _authBox!.put('language', langCode);
  }

  Map<String, String?> getUserContact() {
    final session = getUserSession();
    if (session == null) return {'address': null, 'phone': null};
    final email = session['email'] as String?;
    if (email == null) return {'address': null, 'phone': null};
    final raw = usersBox.get(email);
    if (raw == null) return {'address': null, 'phone': null};
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    return {
      'address': data['address'] as String?,
      'phone': data['phone'] as String?,
    };
  }

  bool hasUserAddress() {
    final contact = getUserContact();
    final address = contact['address'];
    return address != null && address.isNotEmpty;
  }

  String getUserAddress() {
    final contact = getUserContact();
    return contact['address'] ?? '';
  }

  String getUserProvince() {
    final session = getUserSession();
    if (session == null) return '';
    final email = session['email'] as String?;
    if (email == null) return '';
    final raw = usersBox.get(email);
    if (raw == null) return '';
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    return data['province'] as String? ?? '';
  }

  String getUserCity() {
    final session = getUserSession();
    if (session == null) return '';
    final email = session['email'] as String?;
    if (email == null) return '';
    final raw = usersBox.get(email);
    if (raw == null) return '';
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    return data['city'] as String? ?? '';
  }

  String getUserPhone() {
    final contact = getUserContact();
    return contact['phone'] ?? '';
  }

  String getUserPhoto() {
    final session = getUserSession();
    if (session == null) return '';
    final email = session['email'] as String?;
    if (email == null) return '';
    final raw = usersBox.get(email);
    if (raw == null) return '';
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    return data['photo'] as String? ?? '';
  }

  Future<void> updateUserProfile(Map<String, dynamic> updates) async {
    final session = getUserSession();
    if (session == null) return;
    final email = session['email'] as String?;
    if (email == null) return;
    final raw = usersBox.get(email);
    if (raw == null) return;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    data.addAll(updates);
    await usersBox.put(email, data);
    if (updates.containsKey('name')) {
      await _authBox!.put('user_name', updates['name']);
    }
  }

  double? getVoucher() {
    final session = getUserSession();
    if (session == null) return null;
    final email = session['email'] as String?;
    if (email == null) return null;
    final raw = usersBox.get(email);
    if (raw == null) return null;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    return (data['voucher'] as num?)?.toDouble();
  }

  Future<void> setVoucher(double? discount) async {
    await updateUserProfile({'voucher': discount});
  }

  // ===== USERS =====

  List<Map<String, dynamic>> getAllUsers() {
    final users = <Map<String, dynamic>>[];
    for (final key in usersBox.keys) {
      final user = usersBox.get(key);
      if (user != null && user is Map) {
        users.add(Map<String, dynamic>.from(user));
      }
    }
    return users;
  }

  Future<void> toggleUserActive(String email) async {
    final user = usersBox.get(email);
    if (user != null && user is Map) {
      final data = Map<String, dynamic>.from(user);
      data['isActive'] = data['isActive'] == false ? true : false;
      await usersBox.put(email, data);
    }
  }

  Future<void> saveUser(Map<String, dynamic> userData) async {
    await usersBox.put(userData['email'] as String, userData);
  }

  String? getUserEmailById(String userId) {
    for (final key in usersBox.keys) {
      final raw = usersBox.get(key);
      if (raw is Map && raw['id'] == userId) {
        return key as String?;
      }
    }
    return null;
  }

  Future<void> deleteUser(String email) async {
    await usersBox.delete(email);
  }

  Future<void> markEmailVerified(String email) async {
    final raw = usersBox.get(email);
    if (raw == null || raw is! Map) return;
    final data = Map<String, dynamic>.from(raw);
    data['isEmailVerified'] = true;
    data['isPhoneVerified'] = true;
    await usersBox.put(email, data);
    await SupabaseService.upsertUser(data);
  }

  bool isEmailVerified(String email) {
    final raw = usersBox.get(email);
    if (raw == null || raw is! Map) return false;
    final data = Map<String, dynamic>.from(raw);
    return data['isEmailVerified'] == true || data['isPhoneVerified'] == true;
  }

  Future<void> markPhoneVerified(String email) => markEmailVerified(email);

  bool isPhoneVerified(String email) => isEmailVerified(email);

  Future<String> resetPassword(String email) async {
    final raw = usersBox.get(email);
    if (raw == null || raw is! Map) return '';
    final data = Map<String, dynamic>.from(raw);
    final newPass = 'user${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}';
    data['password'] = newPass;
    await usersBox.put(email, data);
    return newPass;
  }

  // ===== CART =====

  List<CartItemModel> getCartItems() {
    return cartBox.values.toList();
  }

  Future<void> saveCartItem(CartItemModel item) async {
    await cartBox.put(item.id, item);
  }

  Future<void> deleteCartItem(String id) async {
    await cartBox.delete(id);
  }

  Future<void> clearCart() async {
    await cartBox.clear();
  }

  // ===== PRODUCTS =====

  List<ProductModel> getProducts() {
    return productsBox.values.cast<ProductModel>().toList();
  }

  List<ProductModel> getActiveProducts() {
    return productsBox.values
        .cast<ProductModel>()
        .where((p) => p.isActive)
        .toList();
  }

  ProductModel? getProductById(String id) {
    return productsBox.get(id);
  }

  Future<void> saveProduct(ProductModel product) async {
    await productsBox.put(product.id, product);
    try {
      await SupabaseService.upsertProduct(product);
    } catch (_) {}
  }

  Future<void> deleteProduct(String id) async {
    await productsBox.delete(id);
    try {
      await SupabaseService.deleteProduct(id);
    } catch (_) {}
  }

  Future<void> toggleProductActive(String id) async {
    final product = productsBox.get(id);
    if (product != null) {
      final updated = product.copyWith(isActive: !product.isActive);
      await productsBox.put(id, updated);
      try {
        await SupabaseService.upsertProduct(updated);
      } catch (_) {}
    }
  }

  // ===== CATEGORIES =====

  List<CategoryModel> getCategories() {
    return categoriesBox.values.cast<CategoryModel>().toList();
  }

  CategoryModel? getCategoryById(String id) {
    return categoriesBox.get(id);
  }

  Future<void> saveCategory(CategoryModel category) async {
    await categoriesBox.put(category.id, category);
  }

  Future<void> deleteCategory(String id) async {
    await categoriesBox.delete(id);
  }

  // ===== ORDERS =====

  List<OrderModel> getOrders() {
    return ordersBox.values.toList();
  }

  List<OrderModel> getUserOrders(String userId) {
    return ordersBox.values.where((o) => o.userId == userId).toList();
  }

  OrderModel? getOrderById(String id) {
    return ordersBox.get(id);
  }

  Future<void> saveOrder(OrderModel order) async {
    await ordersBox.put(order.id, order);
    SupabaseService.upsertOrder(order);
  }

  Future<void> updateOrderStatus(String orderId, OrderStatus newStatus) async {
    final order = ordersBox.get(orderId);
    if (order != null) {
      OrderModel updated = order.copyWith(status: newStatus);
      if (newStatus == OrderStatus.shipped) {
        updated = updated.copyWith(shippedDate: DateTime.now());
      } else if (newStatus == OrderStatus.delivered) {
        updated = updated.copyWith(deliveredDate: DateTime.now());
      } else if (newStatus == OrderStatus.paid) {
        updated = updated.copyWith(paymentDate: DateTime.now());
      }
      await ordersBox.put(orderId, updated);
      SupabaseService.upsertOrder(updated);
    }
  }

  Future<void> updateOrderTracking(String orderId, String trackingNumber) async {
    final order = ordersBox.get(orderId);
    if (order != null) {
      await ordersBox.put(
        orderId,
        order.copyWith(trackingNumber: trackingNumber),
      );
    }
  }

  Future<void> updatePaymentProof(String orderId, String proofUrl) async {
    final order = ordersBox.get(orderId);
    if (order != null) {
      await ordersBox.put(
        orderId,
        order.copyWith(paymentProof: proofUrl),
      );
    }
  }

  // ===== CHAT MESSAGES =====

  List<ChatMessageModel> getMessages(String userEmail) {
    final all = messagesBox.values
        .map((e) => ChatMessageModel.fromMap(Map<String, dynamic>.from(e)))
        .where((m) =>
            // Messages from this user
            (m.senderEmail == userEmail) ||
            // Messages from admin TO this user
            (m.senderRole == 'admin' && m.receiverEmail == userEmail))
        .toList();
    all.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return all;
  }

  List<ConversationInfo> getAllConversations() {
    final seen = <String, ConversationInfo>{};
    for (final raw in messagesBox.values) {
      final m = ChatMessageModel.fromMap(Map<String, dynamic>.from(raw));
      // User sent a message (private chat)
      if (m.senderRole == 'user') {
        seen[m.senderEmail] = ConversationInfo(
          email: m.senderEmail,
          type: ConversationType.private,
        );
      }
      // Admin sent a message to a user (order chat)
      if (m.senderRole == 'admin' && m.receiverEmail != null) {
        seen[m.receiverEmail!] = ConversationInfo(
          email: m.receiverEmail!,
          type: ConversationType.order,
        );
      }
    }
    return seen.values.toList();
  }

  List<String> getAllConversationUsers() {
    final seen = <String>{};
    for (final raw in messagesBox.values) {
      final m = ChatMessageModel.fromMap(Map<String, dynamic>.from(raw));
      // User sent a message
      if (m.senderRole == 'user') {
        seen.add(m.senderEmail);
      }
      // Admin sent a message to a user (has receiverEmail)
      if (m.senderRole == 'admin' && m.receiverEmail != null) {
        seen.add(m.receiverEmail!);
      }
    }
    return seen.toList();
  }

  int getUnreadCount(String userEmail) {
    return messagesBox.values
        .map((e) => ChatMessageModel.fromMap(Map<String, dynamic>.from(e)))
        .where((m) => m.senderEmail == userEmail && !m.isRead)
        .length;
  }

  Future<void> sendMessage(ChatMessageModel msg) async {
    await messagesBox.put(msg.id, msg.toMap());
    try {
      await SupabaseService.upsertMessage(msg);
    } catch (_) {}
  }

  Future<void> markMessagesRead(String userEmail) async {
    final keys = <String>[];
    final updated = <Map<String, dynamic>>[];
    for (final key in messagesBox.keys) {
      final raw = messagesBox.get(key);
      if (raw == null) continue;
      final m = ChatMessageModel.fromMap(Map<String, dynamic>.from(raw));
      if (m.senderEmail == userEmail && !m.isRead) {
        keys.add(key.toString());
        updated.add(m.copyWith(isRead: true).toMap());
      }
    }
    for (int i = 0; i < keys.length; i++) {
      await messagesBox.put(keys[i], updated[i]);
    }
  }

  // ===== WALLET =====

  double getWalletBalance() {
    final session = getUserSession();
    if (session == null) return 0;
    final email = session['email'] as String?;
    if (email == null) return 0;
    final raw = usersBox.get(email);
    if (raw == null) return 0;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    return (data['walletBalance'] as num?)?.toDouble() ?? 0;
  }

  Future<void> topUpWallet(double amount) async {
    final session = getUserSession();
    if (session == null) return;
    final email = session['email'] as String?;
    if (email == null) return;
    final raw = usersBox.get(email);
    if (raw == null) return;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    final currentBalance = (data['walletBalance'] as num?)?.toDouble() ?? 0;
    data['walletBalance'] = currentBalance + amount;
    await usersBox.put(email, data);
  }

  Future<void> deductWallet(double amount) async {
    final session = getUserSession();
    if (session == null) return;
    final email = session['email'] as String?;
    if (email == null) return;
    final raw = usersBox.get(email);
    if (raw == null) return;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    final currentBalance = (data['walletBalance'] as num?)?.toDouble() ?? 0;
    data['walletBalance'] = currentBalance - amount;
    await usersBox.put(email, data);
  }

  // ===== POINTS =====

  int getPointsBalance() {
    final session = getUserSession();
    if (session == null) return 0;
    final email = session['email'] as String?;
    if (email == null) return 0;
    final raw = usersBox.get(email);
    if (raw == null) return 0;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    return ((data['pointsBalance'] ?? data['points']) as num?)?.toInt() ?? 0;
  }

  Future<void> addPoints(int points) async {
    final session = getUserSession();
    if (session == null) return;
    final email = session['email'] as String?;
    if (email == null) return;
    final raw = usersBox.get(email);
    if (raw == null) return;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    final updated = (((data['pointsBalance'] ?? data['points']) as num?)?.toInt() ?? 0) + points;
    data['pointsBalance'] = updated;
    data['points'] = updated;
    await usersBox.put(email, data);
    SupabaseService.upsertUser(data);
  }

  Future<void> deductPoints(int points) async {
    final session = getUserSession();
    if (session == null) return;
    final email = session['email'] as String?;
    if (email == null) return;
    final raw = usersBox.get(email);
    if (raw == null) return;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    final current = ((data['pointsBalance'] ?? data['points']) as num?)?.toInt() ?? 0;
    final updated = (current - points).clamp(0, current);
    data['pointsBalance'] = updated;
    data['points'] = updated;
    await usersBox.put(email, data);
    SupabaseService.upsertUser(data);
  }

  int getPointsBalanceByEmail(String email) {
    final raw = usersBox.get(email);
    if (raw == null) return 0;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    return ((data['pointsBalance'] ?? data['points']) as num?)?.toInt() ?? 0;
  }

  Future<void> setPointsBalanceByEmail(String email, int points) async {
    final raw = usersBox.get(email);
    if (raw == null) return;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    data['pointsBalance'] = points;
    await usersBox.put(email, data);
  }

  Future<void> addTopUpRecord(Map<String, dynamic> record) async {
    final id = record['id'] ?? DateTime.now().millisecondsSinceEpoch.toString();
    await walletBox.put(id, record);
  }

  List<Map<String, dynamic>> getTopUpRecords({String? userEmail}) {
    final records = <Map<String, dynamic>>[];
    for (final key in walletBox.keys) {
      final raw = walletBox.get(key);
      if (raw == null || raw is! Map) continue;
      final record = Map<String, dynamic>.from(raw);
      if (userEmail == null || record['userEmail'] == userEmail) {
        records.add(record);
      }
    }
    records.sort((a, b) => (b['timestamp'] as String).compareTo(a['timestamp'] as String));
    return records;
  }

  List<Map<String, dynamic>> getPendingTopUps() {
    return getTopUpRecords().where((r) => r['status'] == 'pending').toList();
  }

  Future<void> updateTopUpStatus(String id, String status) async {
    final raw = walletBox.get(id);
    if (raw == null || raw is! Map) return;
    final record = Map<String, dynamic>.from(raw);
    record['status'] = status;
    await walletBox.put(id, record);
  }

  // ===== COMPLAINTS =====

  Future<void> addComplaint(Map<String, dynamic> complaint) async {
    final id = complaint['id'] ?? DateTime.now().millisecondsSinceEpoch.toString();
    await complaintsBox.put(id, complaint);
    SupabaseService.upsertComplaint(complaint);
  }

  List<Map<String, dynamic>> getComplaints({String? userEmail}) {
    final list = <Map<String, dynamic>>[];
    for (final key in complaintsBox.keys) {
      final raw = complaintsBox.get(key);
      if (raw == null || raw is! Map) continue;
      final c = Map<String, dynamic>.from(raw);
      if (userEmail == null || c['userEmail'] == userEmail) {
        list.add(c);
      }
    }
    list.sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));
    return list;
  }

  List<Map<String, dynamic>> getPendingComplaints() {
    return getComplaints().where((c) => c['status'] == 'pending').toList();
  }

  Future<void> updateComplaintStatus(String id, String status) async {
    final raw = complaintsBox.get(id);
    if (raw == null || raw is! Map) return;
    final c = Map<String, dynamic>.from(raw);
    c['status'] = status;
    if (status == 'resolved' || status == 'rejected') {
      c['resolvedAt'] = DateTime.now().toIso8601String();
    }
    await complaintsBox.put(id, c);
    SupabaseService.upsertComplaint(c);
  }

  Future<void> updateComplaintAiTriage(String id, Map<String, dynamic> aiTriage) async {
    final raw = complaintsBox.get(id);
    if (raw == null || raw is! Map) return;
    final c = Map<String, dynamic>.from(raw);
    c['aiTriage'] = aiTriage;
    await complaintsBox.put(id, c);
    SupabaseService.upsertComplaint(c);
  }

  // ===== RC BALANCE =====

  double getRcBalance() {
    final raw = usersBox.get('rc_balance');
    if (raw == null) return 0;
    return (raw as num).toDouble();
  }

  Future<void> deductRcBalance(double amount) async {
    final current = getRcBalance();
    await usersBox.put('rc_balance', current + amount);
  }

  double getTotalLossFromComplaints() {
    final complaints = getComplaints().where((c) => c['status'] == 'resolved').toList();
    return complaints.fold<double>(0, (sum, c) => sum + ((c['refundAmount'] as num?)?.toDouble() ?? 0));
  }

  double getTotalShippingLoss() {
    final delivered = getOrders().where((o) => o.status == OrderStatus.delivered).toList();
    return delivered.fold<double>(0, (sum, o) {
      final loss = o.actualShippingCost - o.shippingCost;
      return sum + (loss > 0 ? loss : 0);
    });
  }

  double getTotalVoucherLoss() {
    final delivered = getOrders().where((o) => o.status == OrderStatus.delivered).toList();
    return delivered.fold<double>(0, (sum, o) => sum + o.voucherDiscount);
  }

  double getTotalWalletDiscountLoss() {
    final delivered = getOrders().where((o) => o.status == OrderStatus.delivered).toList();
    return delivered.fold<double>(0, (sum, o) => sum + o.walletDiscount);
  }

  double getTotalLoss() {
    return getTotalLossFromComplaints() +
        getTotalShippingLoss() +
        getTotalVoucherLoss() +
        getTotalWalletDiscountLoss();
  }

  double getTotalAdminFeeProfit() {
    final records = getTopUpRecords().where((r) => r['status'] == 'completed').toList();
    return records.fold<double>(0, (sum, r) => sum + ((r['adminFee'] as num?)?.toDouble() ?? 0));
  }

  // ===== VOUCHERS =====

  Future<void> addVoucher(Map<String, dynamic> voucher) async {
    final id = voucher['id'] ?? DateTime.now().millisecondsSinceEpoch.toString();
    voucher['id'] = id;
    await vouchersBox.put(id, voucher);
    SupabaseService.upsertVoucher(voucher);
  }

  List<Map<String, dynamic>> getVouchers() {
    final currentEmail = getUserSession()?['email'] as String?;
    final list = <Map<String, dynamic>>[];
    for (final key in vouchersBox.keys) {
      final raw = vouchersBox.get(key);
      if (raw == null || raw is! Map) continue;
      final v = Map<String, dynamic>.from(raw);
      final ownerEmail = v['ownerEmail'] as String?;
      // Tampilkan voucher publik (ownerEmail == null) atau voucher milik user yang login
      if (ownerEmail == null || ownerEmail.isEmpty || ownerEmail == currentEmail) {
        list.add(v);
      }
    }
    list.sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));
    return list;
  }

  List<Map<String, dynamic>> getActiveVouchers() {
    return getVouchers().where((v) => v['isActive'] == true).toList();
  }

  Future<void> updateVoucher(String id, Map<String, dynamic> data) async {
    await vouchersBox.put(id, data);
    SupabaseService.upsertVoucher(data);
  }

  Future<void> deleteVoucher(String id) async {
    await vouchersBox.delete(id);
    SupabaseService.deleteVoucher(id);
  }

  List<String> getRedeemedVoucherIds() {
    final session = getUserSession();
    if (session == null) return [];
    final email = session['email'] as String?;
    if (email == null) return [];
    final raw = usersBox.get(email);
    if (raw == null || raw is! Map) return [];
    final data = Map<String, dynamic>.from(raw);
    final list = data['redeemedVouchers'];
    if (list is List) return list.cast<String>();
    return [];
  }

  Future<void> addRedeemedVoucherId(String voucherId) async {
    final session = getUserSession();
    if (session == null) return;
    final email = session['email'] as String?;
    if (email == null) return;
    final raw = usersBox.get(email);
    if (raw == null || raw is! Map) return;
    final data = Map<String, dynamic>.from(raw);
    final list = (data['redeemedVouchers'] is List)
        ? List<String>.from(data['redeemedVouchers'] as List)
        : <String>[];
    if (!list.contains(voucherId)) {
      list.add(voucherId);
      data['redeemedVouchers'] = list;
      await usersBox.put(email, data);
      SupabaseService.upsertUser(data);
    }
  }

  List<Map<String, dynamic>> getUserRedeemedVouchers() {
    final ids = getRedeemedVoucherIds();
    if (ids.isEmpty) return [];
    return getActiveVouchers().where((v) {
      final id = v['id'] as String? ?? '';
      return ids.contains(id);
    }).toList();
  }

  // ===== REVIEWS =====

  Future<void> addReview(Map<String, dynamic> review) async {
    final id = review['id'] ?? DateTime.now().millisecondsSinceEpoch.toString();
    await reviewsBox.put(id, review);
    _updateProductRating(review['productId'] as String);
  }

  List<Map<String, dynamic>> getProductReviews(String productId) {
    final list = <Map<String, dynamic>>[];
    for (final key in reviewsBox.keys) {
      final raw = reviewsBox.get(key);
      if (raw == null || raw is! Map) continue;
      final r = Map<String, dynamic>.from(raw);
      if (r['productId'] == productId) {
        list.add(r);
      }
    }
    list.sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));
    return list;
  }

  List<Map<String, dynamic>> getAllReviews() {
    final list = <Map<String, dynamic>>[];
    for (final key in reviewsBox.keys) {
      final raw = reviewsBox.get(key);
      if (raw == null || raw is! Map) continue;
      list.add(Map<String, dynamic>.from(raw));
    }
    list.sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));
    return list;
  }

  List<Map<String, dynamic>> getReviewsByUserEmail(String userEmail) {
    final list = <Map<String, dynamic>>[];
    for (final key in reviewsBox.keys) {
      final raw = reviewsBox.get(key);
      if (raw == null || raw is! Map) continue;
      final r = Map<String, dynamic>.from(raw);
      if (r['userEmail'] == userEmail) {
        list.add(r);
      }
    }
    list.sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));
    return list;
  }

  bool hasUserReviewedProductInOrder(String orderId, String productId, String userEmail) {
    for (final key in reviewsBox.keys) {
      final raw = reviewsBox.get(key);
      if (raw == null || raw is! Map) continue;
      final r = Map<String, dynamic>.from(raw);
      if (r['orderId'] == orderId && r['productId'] == productId && r['userEmail'] == userEmail) {
        return true;
      }
    }
    return false;
  }

  bool hasUserReviewedOrder(String orderId, String userEmail) {
    for (final key in reviewsBox.keys) {
      final raw = reviewsBox.get(key);
      if (raw == null || raw is! Map) continue;
      final r = Map<String, dynamic>.from(raw);
      if (r['orderId'] == orderId && r['userEmail'] == userEmail) {
        return true;
      }
    }
    return false;
  }

  bool hasUserReviewedAllItemsInOrder(String orderId, String userEmail, List<String> productIds) {
    int reviewedCount = 0;
    for (final key in reviewsBox.keys) {
      final raw = reviewsBox.get(key);
      if (raw == null || raw is! Map) continue;
      final r = Map<String, dynamic>.from(raw);
      if (r['orderId'] == orderId && r['userEmail'] == userEmail && productIds.contains(r['productId'])) {
        reviewedCount++;
      }
    }
    return reviewedCount >= productIds.length;
  }

  Future<void> updateReviewReply(String reviewId, String reply) async {
    final raw = reviewsBox.get(reviewId);
    if (raw == null || raw is! Map) return;
    final r = Map<String, dynamic>.from(raw);
    r['adminReply'] = reply;
    r['repliedAt'] = DateTime.now().toIso8601String();
    await reviewsBox.put(reviewId, r);
  }

  // ===== NOTIFICATIONS =====

  Future<void> saveNotification(NotificationModel notif) async {
    await notificationsBox.put(notif.id, notif.toMap());
    // Fire-and-forget remote upsert but don't crash local flow on network issues.
    try {
      await SupabaseService.upsertNotification(notif);
    } catch (_) {}
  }

  List<NotificationModel> getNotifications() {
    final list = <NotificationModel>[];
    for (final key in notificationsBox.keys) {
      final raw = notificationsBox.get(key);
      if (raw == null || raw is! Map) continue;
      list.add(NotificationModel.fromMap(Map<String, dynamic>.from(raw)));
    }
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  bool _notificationMatchesRecipient(
    Map raw, {
    String? recipient,
    String? email,
    String? userId,
  }) {
    final r = raw['recipient'] as String? ?? '';
    if (recipient == null && email == null && userId == null) return true;
    if (recipient == 'admin') {
      return r == 'admin' || r == 'both';
    }
    if (recipient == 'user') {
      if (r == 'both' || r == 'user') return true; // legacy compat
      if (email != null && email.isNotEmpty && r == email) return true;
      if (userId != null && userId.isNotEmpty && r == userId) return true;
      return false;
    }
    if (recipient != null) {
      return r == recipient || r == 'both';
    }
    // No role passed, match by identity.
    if (email != null && email.isNotEmpty && r == email) return true;
    if (userId != null && userId.isNotEmpty && r == userId) return true;
    return false;
  }

  int getUnreadNotificationCount({String? recipient}) {
    int count = 0;
    for (final key in notificationsBox.keys) {
      final raw = notificationsBox.get(key);
      if (raw == null || raw is! Map) continue;
      if (raw['isRead'] == true) continue;
      if (!_notificationMatchesRecipient(raw, recipient: recipient)) continue;
      count++;
    }
    return count;
  }

  int getUnreadNotificationCountForUser({String? email, String? userId}) {
    int count = 0;
    for (final key in notificationsBox.keys) {
      final raw = notificationsBox.get(key);
      if (raw == null || raw is! Map) continue;
      if (raw['isRead'] == true) continue;
      if (_notificationMatchesRecipient(raw, recipient: 'user', email: email, userId: userId)) {
        count++;
      }
    }
    return count;
  }

  Future<void> markNotificationAsRead(String id) async {
    final raw = notificationsBox.get(id);
    if (raw == null || raw is! Map) return;
    final data = Map<String, dynamic>.from(raw);
    data['isRead'] = true;
    await notificationsBox.put(id, data);
    try {
      await SupabaseService.upsertNotification(NotificationModel.fromMap(data));
    } catch (_) {}
  }

  Future<void> markAllNotificationsAsRead({
    String? recipient,
    String? email,
    String? userId,
  }) async {
    for (final key in notificationsBox.keys) {
      final raw = notificationsBox.get(key);
      if (raw == null || raw is! Map) continue;
      if (!_notificationMatchesRecipient(raw,
          recipient: recipient, email: email, userId: userId)) {
        continue;
      }
      final data = Map<String, dynamic>.from(raw);
      if (data['isRead'] == true) continue;
      data['isRead'] = true;
      await notificationsBox.put(key, data);
      // Best-effort sync for scoped reads.
      try {
        await SupabaseService.upsertNotification(NotificationModel.fromMap(data));
      } catch (_) {}
    }
  }

  Future<void> deleteNotification(String id) async {
    await notificationsBox.delete(id);
  }

  Future<void> clearNotifications() async {
    await notificationsBox.clear();
  }

  void _updateProductRating(String productId) {
    final reviews = getProductReviews(productId);
    if (reviews.isEmpty) return;
    double total = 0;
    for (final r in reviews) {
      total += (r['rating'] as num).toDouble();
    }
    final avg = total / reviews.length;
    final product = getProductById(productId);
    if (product != null) {
      saveProduct(product.copyWith(
        rating: double.parse(avg.toStringAsFixed(1)),
        reviewCount: reviews.length,
      ));
    }
  }
}
