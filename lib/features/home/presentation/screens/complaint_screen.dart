import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/database/hive_db.dart';
import '../../../../core/services/gemini_ai_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/constants/app_constants.dart';

class ComplaintScreen extends StatefulWidget {
  final String orderId;
  final String orderNumber;
  final double orderTotal;

  const ComplaintScreen({
    super.key,
    required this.orderId,
    required this.orderNumber,
    required this.orderTotal,
  });

  @override
  State<ComplaintScreen> createState() => _ComplaintScreenState();
}

class _ComplaintScreenState extends State<ComplaintScreen> {
  final _descCtrl = TextEditingController();
  final List<String> _photoPaths = [];
  final List<Uint8List> _photoBytes = [];
  final List<String> _photoMimes = [];
  bool _isSubmitting = false;

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 75);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      final isPng = picked.name.toLowerCase().endsWith('.png');
      setState(() {
        _photoPaths.add(picked.path);
        _photoBytes.add(bytes);
        _photoMimes.add(isPng ? 'image/png' : 'image/jpeg');
      });
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _photoPaths.removeAt(index);
      _photoBytes.removeAt(index);
      _photoMimes.removeAt(index);
    });
  }

  Future<void> _submitComplaint() async {
    final desc = _descCtrl.text.trim();
    if (desc.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Isi deskripsi komplain terlebih dahulu'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    Map<String, dynamic>? aiTriage;
    final order = HiveDb.instance.getOrderById(widget.orderId);
    final orderedItems =
        order?.items.map((i) => i.name).join(', ') ?? 'Produk Republik Casual';

    if (_photoBytes.isNotEmpty) {
      final prompt = '''
Kamu adalah sistem AI Auto-Triage untuk memverifikasi keluhan/retur produk fashion di toko "Republik Casual".
Produk yang dibeli: "$orderedItems"
Keluhan pembeli: "$desc"

Analisa foto bukti yang dilampirkan pembeli:
1. Cek apakah objek di foto benar merupakan produk fashion ($orderedItems) atau foto acak/tidak relevan (misal foto laptop, ruangan, pemandangan).
2. Cek apakah terlihat kerusakan sesuai keluhan (cacat jahitan, noda, sobek, salah barang/warna).
Tulis jawaban dalam bahasa Indonesia yang objektif, singkat, dan TANPA simbol Markdown (** atau *).

Format JSON Output:
{
  "recommendation": "Layak Disetujui" | "Perlu Tinjauan Manual" | "Kurang Bukti",
  "confidence": 85,
  "summary": "Ringkasan temuan visual pada foto dalam 1-2 kalimat."
}
''';
      try {
        Map<String, dynamic> res;
        try {
          res = await GeminiAiService.analyzeImageJson(
            imageBytes: _photoBytes.first,
            prompt: prompt,
            mimeType: _photoMimes.first,
          );
        } catch (_) {
          await Future.delayed(const Duration(milliseconds: 600));
          res = await GeminiAiService.analyzeImageJson(
            imageBytes: _photoBytes.first,
            prompt: prompt,
            mimeType: _photoMimes.first,
          );
        }
        aiTriage = {
          'recommendation':
              res['recommendation']?.toString() ?? 'Perlu Tinjauan Manual',
          'confidence': (res['confidence'] as num?)?.toInt() ?? 75,
          'summary': res['summary']?.toString() ??
              'Foto telah diperiksa oleh AI.',
        };
      } catch (e) {
        debugPrint('AI Auto-Triage Error: $e');
        aiTriage = {
          'recommendation': 'Perlu Tinjauan Manual',
          'confidence': 0,
          'summary':
              'Analisa AI tertunda saat pengajuan. Admin dapat klik "Analisa Foto dengan AI" di detail komplain.',
        };
      }
    } else {
      aiTriage = {
        'recommendation': 'Perlu Tinjauan Manual',
        'confidence': 0,
        'summary': 'Pembeli tidak melampirkan foto bukti kerusakan.',
      };
    }

    final session = HiveDb.instance.getUserSession();
    final complaint = {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'orderId': widget.orderId,
      'orderNumber': widget.orderNumber,
      'orderTotal': widget.orderTotal,
      'userEmail': session?['email'] ?? '',
      'userName': session?['name'] ?? '',
      'description': desc,
      'photos': _photoPaths,
      'aiTriage': aiTriage,
      'status': 'pending',
      'refundAmount': widget.orderTotal * 0.3,
      'createdAt': DateTime.now().toIso8601String(),
      'resolvedAt': null,
    };

    await HiveDb.instance.addComplaint(complaint);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Komplain berhasil dikirim, menunggu respon admin'),
        backgroundColor: AppColors.primaryBlack,
        behavior: SnackBarBehavior.floating,
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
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
        title: const Text('Ajukan Komplain', style: AppTextStyles.heading4),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.spacingL),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order Info
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppConstants.spacingM),
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(AppConstants.radiusM),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(AppConstants.radiusS),
                    ),
                    child: const Icon(Icons.receipt_outlined, size: 20, color: AppColors.primaryBlack),
                  ),
                  const SizedBox(width: AppConstants.spacingM),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pesanan #${widget.orderNumber}', style: AppTextStyles.labelLarge),
                        const SizedBox(height: 2),
                        Text(
                          'Total: Rp ${widget.orderTotal.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}',
                          style: AppTextStyles.bodySmall.copyWith(color: AppColors.darkGrey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppConstants.spacingXL),

            // Description
            Text('Deskripsi Komplain', style: AppTextStyles.labelLarge),
            const SizedBox(height: AppConstants.spacingS),
            TextField(
              controller: _descCtrl,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: 'Jelaskan masalah yang Anda alami...',
                hintStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.softGrey),
                filled: true,
                fillColor: AppColors.lightGrey,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppConstants.radiusM),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(AppConstants.spacingM),
              ),
            ),

            const SizedBox(height: AppConstants.spacingL),

            // Photos
            Text('Foto Bukti', style: AppTextStyles.labelLarge),
            const SizedBox(height: AppConstants.spacingS),
            Text(
              'Tambahkan foto sebagai bukti pendukung',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.softGrey),
            ),
            const SizedBox(height: AppConstants.spacingM),
            Wrap(
              spacing: AppConstants.spacingM,
              runSpacing: AppConstants.spacingM,
              children: [
                ..._photoBytes.asMap().entries.map((entry) {
                  final index = entry.key;
                  final bytes = entry.value;
                  return Stack(
                    children: [
                      Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppConstants.radiusM),
                          border: Border.all(color: AppColors.borderGrey),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppConstants.radiusM - 1),
                          child: Image.memory(bytes, fit: BoxFit.cover),
                        ),
                      ),
                      Positioned(
                        top: -6,
                        right: -6,
                        child: GestureDetector(
                          onTap: () => _removePhoto(index),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: AppColors.error,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close, size: 14, color: AppColors.pureWhite),
                          ),
                        ),
                      ),
                    ],
                  );
                }),
                if (_photoBytes.length < 3)
                  GestureDetector(
                    onTap: _pickPhoto,
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        color: AppColors.lightGrey,
                        borderRadius: BorderRadius.circular(AppConstants.radiusM),
                        border: Border.all(color: AppColors.borderGrey, style: BorderStyle.solid),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_photo_alternate_outlined, color: AppColors.softGrey, size: 28),
                          const SizedBox(height: 4),
                          Text('Tambah', style: AppTextStyles.caption.copyWith(color: AppColors.softGrey)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: AppConstants.spacingXL),

            // Refund Info
            Container(
              padding: const EdgeInsets.all(AppConstants.spacingM),
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(AppConstants.radiusM),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: AppColors.darkGrey, size: 20),
                  const SizedBox(width: AppConstants.spacingS),
                  Expanded(
                    child: Text(
                      'Jika komplain disetujui, Anda akan mendapatkan pengembalian dana sebesar 30% dari total pesanan (Rp ${(widget.orderTotal * 0.3).toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}).',
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.darkGrey, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppConstants.spacingXL),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submitComplaint,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlack,
                  disabledBackgroundColor: AppColors.lightGrey,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppConstants.radiusM),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 24, height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.pureWhite),
                      )
                    : const Text('Kirim Komplain', style: AppTextStyles.buttonText),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
