import 'package:flutter/material.dart';
import '../../../../core/database/hive_db.dart';
import '../../../../core/services/email_otp_service.dart';
import '../../../../core/theme/app_colors.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String email;
  final String? phone;
  final VoidCallback onVerified;

  const OtpVerificationScreen({
    super.key,
    required this.email,
    this.phone,
    required this.onVerified,
  });

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final _otpCode = List.filled(6, '');
  final _focusNodes = List.generate(6, (_) => FocusNode());
  final _controllers = List.generate(6, (_) => TextEditingController());
  String? _localOtp;
  int _resendSeconds = 60;
  bool _isSending = false;
  bool _isVerifying = false;

  @override
  void initState() {
    super.initState();
    _sendOtp();
  }

  @override
  void dispose() {
    for (final n in _focusNodes) {
      n.dispose();
    }
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _sendOtp() async {
    setState(() {
      _isSending = true;
      _resendSeconds = 60;
    });

    final result = await EmailOtpService.sendOtp(widget.email);
    if (mounted) {
      setState(() {
        _isSending = false;
        if (result['success'] == true) {
          _localOtp = result['otp'] as String?;
        }
      });
      _startResendTimer();
    }
  }

  void _startResendTimer() {
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return false;
      if (_resendSeconds > 0) {
        setState(() => _resendSeconds--);
        return true;
      }
      return false;
    });
  }

  void _onDigitChanged(int index, String value) {
    if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    _otpCode[index] = value;
    setState(() {});

    if (value.isNotEmpty && index < 5) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isNotEmpty && index == 5) {
      // Auto-verify when all 6 digits entered
      if (_otpCode.every((e) => e.isNotEmpty)) {
        _verify();
      }
    }
  }

  Future<void> _verify() async {
    final entered = _otpCode.join();
    if (entered.length < 6 || _isVerifying) return;

    setState(() => _isVerifying = true);

    final isValid = await EmailOtpService.verifyOtp(
      email: widget.email,
      enteredOtp: entered,
      localFallbackOtp: _localOtp,
    );

    setState(() => _isVerifying = false);

    if (!mounted) return;

    if (isValid) {
      await HiveDb.instance.markEmailVerified(widget.email);
      widget.onVerified();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kode OTP salah atau telah kedaluwarsa. Silakan periksa kembali.'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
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
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.pitchBlack),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              // Email Icon
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  gradient: AppColors.blackGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.mark_email_read_outlined,
                  color: AppColors.pureWhite,
                  size: 36,
                ),
              ),
              const SizedBox(height: 28),
              // Title
              const Text(
                'Verifikasi Email Kamu',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.pitchBlack,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              // Subtitle
              RichText(
                text: TextSpan(
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppColors.softGrey,
                    height: 1.5,
                  ),
                  children: [
                    const TextSpan(text: 'Kami telah mengirimkan 6-digit kode OTP ke alamat Gmail:\n'),
                    TextSpan(
                      text: widget.email,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.pitchBlack,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 36),
              // OTP input boxes
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(6, (i) => _otpBox(i)),
              ),

              const SizedBox(height: 36),
              // Verify button
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: (_otpCode.every((e) => e.isNotEmpty) && !_isVerifying)
                      ? _verify
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.pitchBlack,
                    foregroundColor: AppColors.pureWhite,
                    disabledBackgroundColor: AppColors.borderGrey,
                    disabledForegroundColor: AppColors.softGrey,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: _isVerifying
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.pureWhite,
                            ),
                          ),
                        )
                      : const Text(
                          'Verifikasi Akun',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                ),
              ),

              const SizedBox(height: 24),
              // Resend & status
              Center(
                child: _isSending
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Mengirimkan kode ke email...',
                            style: TextStyle(fontSize: 13, color: AppColors.softGrey),
                          ),
                        ],
                      )
                    : _resendSeconds > 0
                        ? Text(
                            'Kirim ulang kode dalam $_resendSeconds detik',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.softGrey,
                            ),
                          )
                        : GestureDetector(
                            onTap: _sendOtp,
                            child: const Text(
                              'Kirim Ulang Kode OTP',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.pitchBlack,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _otpBox(int index) {
    return SizedBox(
      width: 48,
      height: 56,
      child: TextField(
        controller: _controllers[index],
        focusNode: _focusNodes[index],
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        maxLength: 1,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.pitchBlack,
        ),
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: AppColors.lightGrey,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: _otpCode[index].isNotEmpty ? AppColors.pitchBlack : Colors.transparent,
              width: 1.5,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: _otpCode[index].isNotEmpty ? AppColors.pitchBlack : Colors.transparent,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.pitchBlack, width: 2),
          ),
          contentPadding: EdgeInsets.zero,
        ),
        onChanged: (v) => _onDigitChanged(index, v),
      ),
    );
  }
}
