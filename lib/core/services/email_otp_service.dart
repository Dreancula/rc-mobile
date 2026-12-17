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
      final expiresAt = DateTime.now()
          .add(const Duration(minutes: 5))
          .toIso8601String();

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
      final emailSent = await _deliverEmail(toEmail: email.trim(), otp: otp);

      debugPrint(
        '📧 [EmailOtpService] OTP untuk $email: $otp (Terkirim: $emailSent)',
      );

      return {
        'success': true,
        'otp': otp,
        'emailSent': emailSent,
        'message': 'Kode OTP telah dikirim ke $email',
      };
    } catch (e) {
      debugPrint('❌ Error sending OTP: $e');
      return {'success': false, 'message': 'Gagal mengirim OTP: $e'};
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
    // Template Email HTML Republik Casual (table-based + inline style agar
    // tampil konsisten di Gmail, Outlook, dan aplikasi email mobile)
    final year = DateTime.now().year;
    final htmlContent =
        '''
<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <meta name="color-scheme" content="light only">
  <title>Kode Verifikasi Republik Casual</title>
</head>
<body style="margin:0;padding:0;background-color:#efefef;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;">

  <!-- Preheader (teks pratinjau di inbox) -->
  <div style="display:none;max-height:0;overflow:hidden;opacity:0;color:#efefef;font-size:1px;line-height:1px;">
    Kode verifikasi kamu: $otp. Berlaku 5 menit.
  </div>

  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#efefef;">
    <tr>
      <td align="center" style="padding:32px 16px;">

        <table role="presentation" width="520" cellpadding="0" cellspacing="0" border="0" style="width:100%;max-width:520px;background-color:#ffffff;border-radius:20px;overflow:hidden;">

          <!-- HEADER -->
          <tr>
            <td align="center" style="background-color:#111111;padding:36px 24px 30px 24px;">
              <div style="font-size:11px;letter-spacing:4px;color:#9a9a9a;text-transform:uppercase;margin-bottom:10px;">Official Verification</div>
              <div style="font-size:26px;font-weight:900;letter-spacing:5px;color:#ffffff;text-transform:uppercase;">Republik Casual</div>
              <div style="width:40px;height:3px;background-color:#ffffff;margin:16px auto 0 auto;"></div>
            </td>
          </tr>

          <!-- ISI -->
          <tr>
            <td align="center" style="padding:40px 36px 8px 36px;">
              <div style="font-size:42px;line-height:48px;">&#128274;</div>
              <h1 style="margin:14px 0 10px 0;font-size:24px;line-height:30px;font-weight:800;color:#111111;">Verifikasi Akun Kamu</h1>
              <p style="margin:0;font-size:15px;line-height:24px;color:#5f5f5f;">
                Hai! Masukkan kode di bawah ini di aplikasi
                <strong style="color:#111111;">Republik Casual</strong>
                untuk menyelesaikan verifikasi akun kamu.
              </p>
            </td>
          </tr>

          <!-- KODE OTP -->
          <tr>
            <td align="center" style="padding:28px 36px 8px 36px;">
              <table role="presentation" cellpadding="0" cellspacing="0" border="0" style="width:100%;">
                <tr>
                  <td align="center" style="background-color:#f6f6f6;border:2px solid #111111;border-radius:14px;padding:22px 10px;">
                    <div style="font-size:11px;letter-spacing:3px;color:#8a8a8a;text-transform:uppercase;margin-bottom:8px;">Kode OTP</div>
                    <div style="font-family:'Courier New',Courier,monospace;font-size:40px;line-height:46px;font-weight:800;letter-spacing:12px;color:#111111;padding-left:12px;">$otp</div>
                  </td>
                </tr>
              </table>
            </td>
          </tr>

          <!-- MASA BERLAKU -->
          <tr>
            <td align="center" style="padding:18px 36px 8px 36px;">
              <span style="display:inline-block;background-color:#fff4e0;color:#9a5b00;font-size:13px;font-weight:700;padding:8px 16px;border-radius:999px;">
                &#9201; Berlaku selama 5 menit
              </span>
            </td>
          </tr>

          <!-- PERINGATAN KEAMANAN -->
          <tr>
            <td style="padding:24px 36px 36px 36px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#fafafa;border-left:4px solid #111111;border-radius:8px;">
                <tr>
                  <td style="padding:14px 16px;font-size:13px;line-height:20px;color:#666666;">
                    <strong style="color:#111111;">Demi keamanan akun kamu</strong><br>
                    Jangan bagikan kode ini kepada siapa pun, termasuk pihak yang mengaku dari Republik Casual.
                    Kalau kamu tidak merasa memintanya, abaikan saja email ini.
                  </td>
                </tr>
              </table>
            </td>
          </tr>

          <!-- FOOTER -->
          <tr>
            <td align="center" style="background-color:#111111;padding:24px;">
              <div style="font-size:12px;letter-spacing:3px;font-weight:800;color:#ffffff;text-transform:uppercase;">Republik Casual</div>
              <div style="font-size:11px;line-height:18px;color:#8a8a8a;margin-top:8px;">
                Email ini dikirim otomatis, mohon tidak membalas.<br>
                &copy; $year Republik Casual. All rights reserved.
              </div>
            </td>
          </tr>

        </table>

      </td>
    </tr>
  </table>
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
