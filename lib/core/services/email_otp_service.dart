import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../database/hive_db.dart';
import 'supabase_service.dart';

class EmailOtpService {
  EmailOtpService._();

  /// Google Apps Script Webhook URL untuk pengiriman email asli ke Gmail
  static String? emailWebhookUrl =
      'https://script.google.com/macros/s/AKfycbyKZQa8IKer3-nIGO3gxjNNnq_6kd2ZelWlY6qQ21LjVQ274Z0bIp9A5z9FJE6Wrf1f/exec';

  /// Generate 6 digit OTP, simpan ke Supabase, dan kirimkan ke Gmail
  static Future<Map<String, dynamic>> sendOtp(String email) async {
    try {
      // 1. Generate 6 digit angka
      final otp = (100000 + Random().nextInt(900000)).toString();
      final expiresAt =
          DateTime.now().add(const Duration(minutes: 5)).toIso8601String();

      // 2. Simpan OTP ke tabel Supabase 'otp_codes'
      try {
        await SupabaseService.client.from('otp_codes').insert({
          'email': email.trim().toLowerCase(),
          'otp': otp,
          'expires_at': expiresAt,
          'is_used': false,
        });
      } catch (e) {
        debugPrint('⚠️ Warning: Gagal simpan ke tabel otp_codes Supabase: $e');
      }

      // 3. Kirim Email via Webhook / Provider
      final emailSent = await _deliverEmail(
        toEmail: email.trim(),
        otp: otp,
      );

      debugPrint('📧 [EmailOtpService] OTP untuk $email: $otp (Terkirim: $emailSent)');

      return {
        'success': true,
        'otp': otp,
        'emailSent': emailSent,
        'message': 'Kode OTP telah dikirim ke $email',
      };
    } catch (e) {
      debugPrint('❌ Error sending OTP: $e');
      return {
        'success': false,
        'message': 'Gagal mengirim OTP: $e',
      };
    }
  }

  /// Verifikasi OTP yang dimasukkan user
  static Future<bool> verifyOtp({
    required String email,
    required String enteredOtp,
    String? localFallbackOtp,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanOtp = enteredOtp.trim();

    try {
      // 1. Cek di Supabase tabel 'otp_codes'
      final response = await SupabaseService.client
          .from('otp_codes')
          .select()
          .eq('email', cleanEmail)
          .eq('otp', cleanOtp)
          .eq('is_used', false)
          .gt('expires_at', DateTime.now().toIso8601String())
          .order('created_at', ascending: false)
          .limit(1);

      if (response.isNotEmpty) {
        final id = response.first['id'];
        await SupabaseService.client
            .from('otp_codes')
            .update({'is_used': true})
            .eq('id', id);

        await HiveDb.instance.markEmailVerified(cleanEmail);
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ Fallback verifikasi lokal: $e');
    }

    // 2. Fallback verifikasi jika database offline
    if (localFallbackOtp != null && localFallbackOtp == cleanOtp) {
      await HiveDb.instance.markEmailVerified(cleanEmail);
      return true;
    }

    return false;
  }

  /// Pengiriman Email HTML ke Gmail pengguna
  static Future<bool> _deliverEmail({
    required String toEmail,
    required String otp,
  }) async {
    // Template Email HTML Republik Casual
    final htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #f7f7f7; margin: 0; padding: 30px; }
    .card { max-width: 480px; margin: 0 auto; background: #ffffff; border-radius: 16px; padding: 36px; border: 1px solid #eeeeee; box-shadow: 0 4px 16px rgba(0,0,0,0.06); }
    .header { text-align: center; margin-bottom: 24px; }
    .logo { font-size: 20px; font-weight: 900; letter-spacing: 2px; color: #111111; text-transform: uppercase; }
    .title { font-size: 20px; font-weight: 700; color: #111111; margin-top: 16px; margin-bottom: 8px; }
    .desc { font-size: 14px; color: #666666; line-height: 1.6; margin-bottom: 28px; }
    .otp-box { background: #f4f4f4; border-radius: 12px; padding: 20px; text-align: center; letter-spacing: 8px; font-size: 32px; font-weight: 800; color: #000000; font-family: monospace; border: 1px dashed #cccccc; margin-bottom: 24px; }
    .notice { font-size: 12px; color: #999999; text-align: center; line-height: 1.5; }
    .footer { text-align: center; margin-top: 30px; font-size: 11px; color: #aaaaaa; }
  </style>
</head>
<body>
  <div class="card">
    <div class="header">
      <div class="logo">REPUBLIK CASUAL</div>
      <div class="title">Verifikasi Akun Kamu</div>
      <div class="desc">Gunakan kode verifikasi (OTP) berikut untuk menyelesaikan verifikasi akun Republik Casual kamu:</div>
    </div>
    
    <div class="otp-box">$otp</div>

    <div class="notice">
      Kode ini berlaku selama <strong>5 menit</strong>.<br>
      Demi keamanan akun, jangan pernah bagikan kode ini kepada siapa pun.
    </div>
  </div>
  <div class="footer">
    &copy; ${DateTime.now().year} Republik Casual. All rights reserved.
  </div>
</body>
</html>
''';

    // Jika ada webhook URL (Google Apps Script / Brevo / Resend)
    if (emailWebhookUrl != null && emailWebhookUrl!.isNotEmpty) {
      try {
        final res = await http.post(
          Uri.parse(emailWebhookUrl!),
          headers: {'Content-Type': 'text/plain'},
          body: jsonEncode({
            'to': toEmail,
            'subject': '[$otp] Kode Verifikasi Republik Casual',
            'html': htmlContent,
            'otp': otp,
          }),
        );
        debugPrint('📧 Google Apps Script response status: ${res.statusCode}');
        return res.statusCode == 200 ||
            res.statusCode == 201 ||
            res.statusCode == 302;
      } catch (e) {
        debugPrint('⚠️ Gagal memanggil email webhook: $e');
      }
    }

    return true;
  }
}
