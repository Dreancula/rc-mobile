import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:rc_mobile_v2/core/database/hive_db.dart';
import 'package:rc_mobile_v2/features/home/domain/models/order_model.dart';

class GoogleSheetsService {
  static const String _webhookKey = 'google_sheets_webhook_url';
  static const String _sheetUrlKey = 'google_sheets_doc_url';

  /// Ambil URL webhook yang tersimpan di Hive, atau default
  static String getSavedWebhookUrl() {
    final box = HiveDb.instance.authBox;
    return box.get(
      _webhookKey,
      defaultValue:
          'https://script.google.com/macros/s/AKfycbwD2YMIrPFgiSw3kw2xNM8dZZHjTLB1UMhS9IkVlfUtEwdXGGcLh9xH7SmrXz7sFMfMPw/exec',
    ) as String;
  }

  /// Simpan URL webhook ke Hive
  static Future<void> saveWebhookUrl(String url) async {
    final box = HiveDb.instance.authBox;
    await box.put(_webhookKey, url.trim());
  }

  /// Ambil URL Google Spreadsheet yang tersimpan di Hive, atau default
  static String getSavedSheetUrl() {
    final box = HiveDb.instance.authBox;
    final saved = box.get(_sheetUrlKey, defaultValue: '') as String;
    if (saved.trim().isNotEmpty) return saved;
    return 'https://docs.google.com/spreadsheets/d/1aU_Lad9XILvsKVVLuQ6HXnVC9wv8u_OXGJMECI27Nkk/edit?usp=sharing';
  }

  /// Simpan URL Google Spreadsheet ke Hive
  static Future<void> saveSheetUrl(String url) async {
    final box = HiveDb.instance.authBox;
    await box.put(_sheetUrlKey, url.trim());
  }

  /// Format dan kirim data komprehensif ke Google Sheets (Dashboard, Transaksi, & Garansi)
  static Future<Map<String, dynamic>> pushOrdersToSheets({
    required List<OrderModel> orders,
    required String webhookUrl,
  }) async {
    final cleanUrl = webhookUrl.trim();
    if (cleanUrl.isEmpty) {
      return {
        'success': false,
        'message': 'URL Webhook Google Apps Script belum diisi.',
      };
    }

    if (orders.isEmpty) {
      return {
        'success': false,
        'message': 'Tidak ada data pesanan pada periode filter yang dipilih.',
      };
    }

    // Deduplikasi pesanan berdasarkan orderNumber agar 100% unik
    final uniqueOrdersMap = <String, OrderModel>{};
    for (final o in orders) {
      uniqueOrdersMap[o.orderNumber] = o;
    }
    final uniqueOrders = uniqueOrdersMap.values.toList();

    String formatDate(DateTime d) {
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} '
          '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }

    // 1. Tab Finansial & Transaksi
    final ordersPayload = uniqueOrders.map((o) {
      final itemsSummary = o.items.map((item) => item.name).join(', ');
      final subtotal = o.items.fold<double>(0, (sum, item) => sum + item.price);
      final courierInfo = o.courier != null ? '${o.courier} (${o.courierService ?? "-"})' : '-';

      return {
        'orderNumber': o.orderNumber,
        'orderDate': formatDate(o.orderDate),
        'customerName': o.userName,
        'customerEmail': o.userId,
        'customerPhone': o.userPhone,
        'customerAddress': o.userAddress,
        'itemsSummary': itemsSummary.isNotEmpty ? itemsSummary : '-',
        'subtotal': subtotal,
        'voucherDiscount': o.voucherDiscount,
        'walletDiscount': o.walletDiscount,
        'shippingCost': o.shippingCost,
        'totalAmount': o.totalPrice,
        'paymentMethod': o.paymentMethod.displayName,
        'courierInfo': courierInfo,
        'trackingNumber': o.trackingNumber ?? '-',
        'status': o.status.displayName,
        'shippedDate': o.shippedDate != null ? formatDate(o.shippedDate!) : '-',
        'deliveredDate': o.deliveredDate != null ? formatDate(o.deliveredDate!) : '-',
      };
    }).toList();

    // 2. Tab Monitoring Garansi & Smart Packaging QR
    final warrantiesPayload = uniqueOrders.map((o) {
      String verificationStatus = 'Menunggu Penerimaan';
      if (o.status == OrderStatus.delivered) {
        verificationStatus = o.isVerified
            ? 'Terverifikasi (Stiker QR)'
            : 'Tanpa Garansi (Bungkus Dibuang)';
      }

      String remainingText = '-';
      if (o.isVerified) {
        if (o.isWarrantyActive) {
          final remaining = o.warrantyRemaining;
          final days = remaining?.inDays ?? 0;
          final hours = (remaining?.inHours ?? 0) % 24;
          remainingText = '$days Hari $hours Jam';
        } else {
          remainingText = 'Masa Garansi Berakhir';
        }
      }

      String returnStatusText = 'Tidak Ada Retur';
      if (o.returnStatus == 'requested') {
        returnStatusText = 'Menunggu Tinjauan Admin';
      } else if (o.returnStatus == 'approved') {
        returnStatusText = 'Retur Disetujui';
      } else if (o.returnStatus == 'rejected') {
        returnStatusText = 'Retur Ditolak';
      }

      return {
        'orderNumber': o.orderNumber,
        'customerName': o.userName,
        'manualCode': o.manualCode ?? '-',
        'verificationStatus': verificationStatus,
        'verifiedAt': o.verifiedAt != null ? formatDate(o.verifiedAt!) : '-',
        'warrantyExpiresAt': o.warrantyExpiresAt != null ? formatDate(o.warrantyExpiresAt!) : '-',
        'remainingTime': remainingText,
        'returnStatus': returnStatusText,
        'returnReason': o.returnReason ?? '-',
        'unboxingVideoUrl': o.unboxingVideoUrl ?? '-',
      };
    }).toList();

    // 3. Tab Ringkasan Eksekutif (Dashboard KPI)
    final totalGrossSales = uniqueOrders.fold<double>(0, (sum, o) => sum + o.totalPrice);
    final totalShipping = uniqueOrders.fold<double>(0, (sum, o) => sum + o.shippingCost);
    final totalVouchers = uniqueOrders.fold<double>(0, (sum, o) => sum + o.voucherDiscount + o.walletDiscount);
    final totalNetRevenue = totalGrossSales - totalShipping + totalVouchers;
    final deliveredCount = uniqueOrders.where((o) => o.status == OrderStatus.delivered).length;
    final verifiedCount = uniqueOrders.where((o) => o.isVerified).length;
    final returnCount = uniqueOrders.where((o) => o.returnStatus != 'none').length;

    final summaryPayload = {
      'totalOrders': uniqueOrders.length,
      'totalGrossSales': totalGrossSales,
      'totalNetRevenue': totalNetRevenue,
      'totalShipping': totalShipping,
      'totalDiscount': totalVouchers,
      'deliveredCount': deliveredCount,
      'verifiedCount': verifiedCount,
      'returnCount': returnCount,
      'returnRate': uniqueOrders.isNotEmpty ? ((returnCount / uniqueOrders.length) * 100).toStringAsFixed(1) : '0.0',
    };

    final payload = {
      'action': 'sync_multi_sheet',
      'source': 'Republik Casual Admin App (Enterprise Edition)',
      'timestamp': DateTime.now().toIso8601String(),
      'summary': summaryPayload,
      'orders': ordersPayload,
      'warranties': warrantiesPayload,
    };

    try {
      var response = await http.post(
        Uri.parse(cleanUrl),
        headers: {'Content-Type': 'text/plain'},
        body: jsonEncode(payload),
      );

      // Google Apps Script web app biasanya mengembalikan 302 redirect
      // setelah POST. Respons JSON sebenarnya ada di URL redirect (GET).
      if (response.statusCode == 301 ||
          response.statusCode == 302 ||
          response.statusCode == 303 ||
          response.statusCode == 307 ||
          response.statusCode == 308) {
        final location = response.headers['location'];
        if (location != null && location.isNotEmpty) {
          final redirectUri = Uri.parse(location);
          final resolved = redirectUri.hasScheme
              ? redirectUri
              : Uri.parse(cleanUrl).resolveUri(redirectUri);
          response = await http.get(resolved);
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        try {
          final resJson = jsonDecode(response.body) as Map<String, dynamic>;
          final isSuccess = resJson['status'] == 'success' || resJson['success'] == true;
          final returnedSheetUrl = resJson['sheetUrl']?.toString().trim() ?? '';
          if (returnedSheetUrl.isNotEmpty) {
            await saveSheetUrl(returnedSheetUrl);
          }
          return {
            'success': isSuccess,
            'message': resJson['message'] ?? 'Berhasil mendorong ${orders.length} transaksi ke 3 Tab Google Sheets!',
            'rowsAdded': resJson['rowsAdded'] ?? orders.length,
            'sheetUrl': returnedSheetUrl.isNotEmpty ? returnedSheetUrl : getSavedSheetUrl(),
          };
        } catch (_) {
          return {
            'success': true,
            'message': 'Berhasil mendorong ${orders.length} transaksi ke 3 Tab Google Sheets!',
            'rowsAdded': orders.length,
            'sheetUrl': getSavedSheetUrl(),
          };
        }
      } else {
        return {
          'success': false,
          'message': 'Gagal menghubungi server Google Sheets (HTTP ${response.statusCode})',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Koneksi error: $e',
      };
    }
  }
}
