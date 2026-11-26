import 'package:rc_mobile_v2/features/home/domain/models/product_model.dart';

enum OrderStatus {
  pending,
  paid,
  processing,
  shipped,
  delivered,
  cancelled;

  String get displayName {
    switch (this) {
      case OrderStatus.pending:
        return 'Menunggu Pembayaran';
      case OrderStatus.paid:
        return 'Dibayar';
      case OrderStatus.processing:
        return 'Diproses';
      case OrderStatus.shipped:
        return 'Dikirim';
      case OrderStatus.delivered:
        return 'Selesai';
      case OrderStatus.cancelled:
        return 'Dibatalkan';
    }
  }
}

enum PaymentMethod {
  qris,
  wallet,
  cod;

  String get displayName {
    switch (this) {
      case PaymentMethod.qris:
        return 'QRIS';
      case PaymentMethod.wallet:
        return 'Dompet Digital RC';
      case PaymentMethod.cod:
        return 'COD (Bayar di Tempat)';
    }
  }
}

class OrderModel {
  final String id;
  final String orderNumber; // Auto-generated: RC-001, RC-002, etc.
  final String userId;
  final String userName;
  final String userAddress;
  final String userPhone;
  final List<ProductModel> items;
  final double totalPrice;
  final double shippingCost;
  final double actualShippingCost;
  final double voucherDiscount;
  final double walletDiscount;
  final OrderStatus status;
  final PaymentMethod paymentMethod;
  final String? paymentProof;
  final DateTime orderDate;
  final DateTime? paymentDate;
  final DateTime? shippedDate;
  final DateTime? deliveredDate;
  final String? courier;
  final String? courierService;
  final String? estimatedDelivery;
  final String? trackingNumber;

  // ===== NEW: QR VERIFICATION & WARRANTY =====
  final String? qrToken;
  final String? manualCode;
  final bool isVerified;
  final DateTime? verifiedAt;
  final DateTime? warrantyExpiresAt;
  final String returnStatus; // 'none', 'requested', 'approved', 'rejected'
  final String? returnReason;
  final String? unboxingVideoUrl;

  const OrderModel({
    required this.id,
    required this.orderNumber,
    required this.userId,
    required this.userName,
    required this.userAddress,
    required this.userPhone,
    required this.items,
    required this.totalPrice,
    required this.shippingCost,
    this.actualShippingCost = 0,
    this.voucherDiscount = 0,
    this.walletDiscount = 0,
    this.status = OrderStatus.pending,
    required this.paymentMethod,
    this.paymentProof,
    required this.orderDate,
    this.paymentDate,
    this.shippedDate,
    this.deliveredDate,
    this.courier,
    this.courierService,
    this.estimatedDelivery,
    this.trackingNumber,
    this.qrToken,
    this.manualCode,
    this.isVerified = false,
    this.verifiedAt,
    this.warrantyExpiresAt,
    this.returnStatus = 'none',
    this.returnReason,
    this.unboxingVideoUrl,
  });

  bool get isWarrantyActive {
    if (!isVerified || warrantyExpiresAt == null) return false;
    return DateTime.now().isBefore(warrantyExpiresAt!);
  }

  Duration? get warrantyRemaining {
    if (!isWarrantyActive) return null;
    final diff = warrantyExpiresAt!.difference(DateTime.now());
    return diff.isNegative ? null : diff;
  }

  OrderModel copyWith({
    String? id,
    String? orderNumber,
    String? userId,
    String? userName,
    String? userAddress,
    String? userPhone,
    List<ProductModel>? items,
    double? totalPrice,
    double? shippingCost,
    double? actualShippingCost,
    double? voucherDiscount,
    double? walletDiscount,
    OrderStatus? status,
    PaymentMethod? paymentMethod,
    String? paymentProof,
    DateTime? orderDate,
    DateTime? paymentDate,
    DateTime? shippedDate,
    DateTime? deliveredDate,
    String? courier,
    String? courierService,
    String? estimatedDelivery,
    String? trackingNumber,
    String? qrToken,
    String? manualCode,
    bool? isVerified,
    DateTime? verifiedAt,
    DateTime? warrantyExpiresAt,
    String? returnStatus,
    String? returnReason,
    String? unboxingVideoUrl,
  }) {
    return OrderModel(
      id: id ?? this.id,
      orderNumber: orderNumber ?? this.orderNumber,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userAddress: userAddress ?? this.userAddress,
      userPhone: userPhone ?? this.userPhone,
      items: items ?? this.items,
      totalPrice: totalPrice ?? this.totalPrice,
      shippingCost: shippingCost ?? this.shippingCost,
      actualShippingCost: actualShippingCost ?? this.actualShippingCost,
      voucherDiscount: voucherDiscount ?? this.voucherDiscount,
      walletDiscount: walletDiscount ?? this.walletDiscount,
      status: status ?? this.status,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentProof: paymentProof ?? this.paymentProof,
      orderDate: orderDate ?? this.orderDate,
      paymentDate: paymentDate ?? this.paymentDate,
      shippedDate: shippedDate ?? this.shippedDate,
      deliveredDate: deliveredDate ?? this.deliveredDate,
      courier: courier ?? this.courier,
      courierService: courierService ?? this.courierService,
      estimatedDelivery: estimatedDelivery ?? this.estimatedDelivery,
      trackingNumber: trackingNumber ?? this.trackingNumber,
      qrToken: qrToken ?? this.qrToken,
      manualCode: manualCode ?? this.manualCode,
      isVerified: isVerified ?? this.isVerified,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      warrantyExpiresAt: warrantyExpiresAt ?? this.warrantyExpiresAt,
      returnStatus: returnStatus ?? this.returnStatus,
      returnReason: returnReason ?? this.returnReason,
      unboxingVideoUrl: unboxingVideoUrl ?? this.unboxingVideoUrl,
    );
  }

  String get statusDisplay => status.displayName;

  factory OrderModel.fromMap(Map<String, dynamic> map) {
    OrderStatus parseStatus(dynamic val) {
      if (val is int && val >= 0 && val < OrderStatus.values.length) {
        return OrderStatus.values[val];
      }
      if (val is String) {
        return OrderStatus.values.firstWhere(
          (e) => e.name == val,
          orElse: () => OrderStatus.pending,
        );
      }
      return OrderStatus.pending;
    }

    PaymentMethod parsePayment(dynamic val) {
      if (val is int && val >= 0 && val < PaymentMethod.values.length) {
        return PaymentMethod.values[val];
      }
      if (val is String) {
        return PaymentMethod.values.firstWhere(
          (e) => e.name == val,
          orElse: () => PaymentMethod.qris,
        );
      }
      return PaymentMethod.qris;
    }

    DateTime? parseDate(dynamic val) {
      if (val == null) return null;
      if (val is DateTime) return val;
      return DateTime.tryParse(val.toString());
    }

    return OrderModel(
      id: map['id'] as String,
      orderNumber: (map['order_number'] ?? map['orderNumber']) as String? ?? 'RC-000',
      userId: (map['user_id'] ?? map['userId']) as String,
      userName: (map['user_name'] ?? map['userName']) as String,
      userAddress: (map['user_address'] ?? map['userAddress']) as String,
      userPhone: (map['user_phone'] ?? map['userPhone']) as String,
      items: ((map['items'] as List?) ?? [])
          .map((e) => ProductModel.fromMap(e as Map<String, dynamic>))
          .toList(),
      totalPrice: ((map['total_price'] ?? map['totalPrice']) as num?)?.toDouble() ?? 0,
      shippingCost: ((map['shipping_cost'] ?? map['shippingCost']) as num?)?.toDouble() ?? 0,
      actualShippingCost: ((map['actual_shipping_cost'] ?? map['actualShippingCost']) as num?)?.toDouble() ?? 0,
      voucherDiscount: ((map['voucher_discount'] ?? map['voucherDiscount']) as num?)?.toDouble() ?? 0,
      walletDiscount: ((map['wallet_discount'] ?? map['walletDiscount']) as num?)?.toDouble() ?? 0,
      status: parseStatus(map['status']),
      paymentMethod: parsePayment(map['payment_method'] ?? map['paymentMethod']),
      paymentProof: (map['payment_proof'] ?? map['paymentProof']) as String?,
      orderDate: parseDate(map['order_date'] ?? map['orderDate']) ?? DateTime.now(),
      paymentDate: parseDate(map['payment_date'] ?? map['paymentDate']),
      shippedDate: parseDate(map['shipped_date'] ?? map['shippedDate']),
      deliveredDate: parseDate(map['delivered_date'] ?? map['deliveredDate']),
      courier: map['courier'] as String?,
      courierService: (map['courier_service'] ?? map['courierService']) as String?,
      estimatedDelivery: (map['estimated_delivery'] ?? map['estimatedDelivery']) as String?,
      trackingNumber: (map['tracking_number'] ?? map['trackingNumber']) as String?,
      qrToken: (map['qr_token'] ?? map['qrToken']) as String?,
      manualCode: (map['manual_code'] ?? map['manualCode']) as String?,
      isVerified: (map['is_verified'] ?? map['isVerified']) as bool? ?? false,
      verifiedAt: parseDate(map['verified_at'] ?? map['verifiedAt']),
      warrantyExpiresAt: parseDate(map['warranty_expires_at'] ?? map['warrantyExpiresAt']),
      returnStatus: (map['return_status'] ?? map['returnStatus']) as String? ?? 'none',
      returnReason: (map['return_reason'] ?? map['returnReason']) as String?,
      unboxingVideoUrl: (map['unboxing_video_url'] ?? map['unboxingVideoUrl']) as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'orderNumber': orderNumber,
      'userId': userId,
      'userName': userName,
      'userAddress': userAddress,
      'userPhone': userPhone,
      'items': items.map((e) => e.toMap()).toList(),
      'totalPrice': totalPrice,
      'shippingCost': shippingCost,
      'actualShippingCost': actualShippingCost,
      'voucherDiscount': voucherDiscount,
      'walletDiscount': walletDiscount,
      'status': status.index,
      'paymentMethod': paymentMethod.index,
      'paymentProof': paymentProof,
      'orderDate': orderDate.toIso8601String(),
      'paymentDate': paymentDate?.toIso8601String(),
      'shippedDate': shippedDate?.toIso8601String(),
      'deliveredDate': deliveredDate?.toIso8601String(),
      'courier': courier,
      'courierService': courierService,
      'estimatedDelivery': estimatedDelivery,
      'trackingNumber': trackingNumber,
      'qrToken': qrToken,
      'manualCode': manualCode,
      'isVerified': isVerified,
      'verifiedAt': verifiedAt?.toIso8601String(),
      'warrantyExpiresAt': warrantyExpiresAt?.toIso8601String(),
      'returnStatus': returnStatus,
      'returnReason': returnReason,
      'unboxingVideoUrl': unboxingVideoUrl,
    };
  }

  Map<String, dynamic> toSupabaseMap() {
    return {
      'id': id,
      'order_number': orderNumber,
      'user_id': userId,
      'user_name': userName,
      'user_address': userAddress,
      'user_phone': userPhone,
      'items': items.map((e) => e.toSupabaseMap()).toList(),
      'total_price': totalPrice,
      'shipping_cost': shippingCost,
      'actual_shipping_cost': actualShippingCost,
      'voucher_discount': voucherDiscount,
      'wallet_discount': walletDiscount,
      'status': status.name,
      'payment_method': paymentMethod.name,
      'payment_proof': paymentProof,
      'order_date': orderDate.toIso8601String(),
      'payment_date': paymentDate?.toIso8601String(),
      'shipped_date': shippedDate?.toIso8601String(),
      'delivered_date': deliveredDate?.toIso8601String(),
      'courier': courier,
      'courier_service': courierService,
      'estimated_delivery': estimatedDelivery,
      'tracking_number': trackingNumber,
      'qr_token': qrToken,
      'manual_code': manualCode,
      'is_verified': isVerified,
      'verified_at': verifiedAt?.toIso8601String(),
      'warranty_expires_at': warrantyExpiresAt?.toIso8601String(),
      'return_status': returnStatus,
      'return_reason': returnReason,
      'unboxing_video_url': unboxingVideoUrl,
    };
  }
}
