import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../../core/services/qr_decoder_service.dart';
import '../../../../core/theme/app_colors.dart';

class QrScannerScreen extends StatefulWidget {
  final String? expectedOrderNumber;
  final String? expectedManualCode;
  final String? expectedQrToken;

  const QrScannerScreen({
    super.key,
    this.expectedOrderNumber,
    this.expectedManualCode,
    this.expectedQrToken,
  });

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen>
    with SingleTickerProviderStateMixin {
  late final MobileScannerController _controller;
  bool _isProcessing = false;
  bool _torchActive = false;
  String? _warningMessage;
  Timer? _warningTimer;
  late AnimationController _animController;
  late Animation<double> _scanAnimation;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      torchEnabled: false,
      formats: const [BarcodeFormat.qrCode],
    );

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _scanAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _warningTimer?.cancel();
    _animController.dispose();
    _controller.dispose();
    super.dispose();
  }

  bool _isValidCode(String rawCode) {
    final hasExpected =
        (widget.expectedOrderNumber?.isNotEmpty ?? false) ||
        (widget.expectedManualCode?.isNotEmpty ?? false) ||
        (widget.expectedQrToken?.isNotEmpty ?? false);
    if (!hasExpected) return true;

    final entered = rawCode.trim().toUpperCase();
    final manualCode = (widget.expectedManualCode ?? '').trim().toUpperCase();
    final qrToken = (widget.expectedQrToken ?? '').trim().toUpperCase();
    final orderNum = (widget.expectedOrderNumber ?? '').trim().toUpperCase();

    return (manualCode.isNotEmpty &&
            (entered == manualCode || entered.contains(manualCode))) ||
        (qrToken.isNotEmpty &&
            (entered == qrToken || entered.contains(qrToken))) ||
        (orderNum.isNotEmpty &&
            entered.contains('VERIF') &&
            entered.contains(orderNum));
  }

  void _showWarning(String message) {
    _warningTimer?.cancel();
    setState(() => _warningMessage = message);
    _warningTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _warningMessage = null);
      }
    });
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) return;

    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue?.trim();
      if (code == null || code.isEmpty) continue;

      if (_isValidCode(code)) {
        _isProcessing = true;
        Navigator.pop(context, code);
        break;
      } else {
        _showWarning(
          'QR tidak cocok dengan pesanan ini. Arahkan ke stiker QR paket.',
        );
      }
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isProcessing) return;

    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );

      if (image == null) return;

      setState(() {
        _isProcessing = true;
        _warningMessage = null;
      });

      String? detectedCode;

      // 1. Coba decode via pure Dart (100% jalan di Windows Desktop, Web, Android, iOS)
      try {
        final bytes = await image.readAsBytes();
        detectedCode = QrDecoderService.decodeFromBytes(bytes);
      } catch (_) {}

      // 2. Fallback ke native mobile_scanner (jika di perangkat mobile)
      if (detectedCode == null || detectedCode.isEmpty) {
        try {
          final BarcodeCapture? capture = await _controller.analyzeImage(
            image.path,
            formats: const [BarcodeFormat.qrCode],
          );
          if (capture != null && capture.barcodes.isNotEmpty) {
            for (final barcode in capture.barcodes) {
              final code = barcode.rawValue;
              if (code != null && code.trim().isNotEmpty) {
                detectedCode = code.trim();
                break;
              }
            }
          }
        } catch (_) {
          // MissingPluginException di Windows desktop diabaikan
        }
      }

      if (!mounted) return;

      if (detectedCode != null && detectedCode.isNotEmpty) {
        if (_isValidCode(detectedCode)) {
          Navigator.pop(context, detectedCode);
          return;
        }
        setState(() => _isProcessing = false);
        _showWarning(
          'QR pada foto tidak cocok dengan pesanan ini. Pilih foto stiker QR yang sesuai.',
        );
        return;
      }

      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tidak dapat membaca kode QR dari foto ini. Pastikan foto QR terlihat jelas dan tegak lurus.',
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menganalisis foto: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _toggleTorch() async {
    try {
      await _controller.toggleTorch();
      setState(() => _torchActive = !_torchActive);
    } catch (_) {}
  }

  void _switchCamera() async {
    try {
      await _controller.switchCamera();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final scanSize = MediaQuery.of(context).size.width * 0.7;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Scan QR Stiker Paket',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: Icon(_torchActive ? Icons.flash_on : Icons.flash_off),
            tooltip: 'Flash',
            onPressed: _toggleTorch,
          ),
          IconButton(
            icon: const Icon(Icons.flip_camera_ios_outlined),
            tooltip: 'Ganti Kamera',
            onPressed: _switchCamera,
          ),
          IconButton(
            icon: const Icon(Icons.photo_library_outlined),
            tooltip: 'Pilih dari Galeri',
            onPressed: _pickFromGallery,
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final scanWindow = Rect.fromCenter(
            center: Offset(
              constraints.maxWidth / 2,
              constraints.maxHeight / 2,
            ),
            width: scanSize,
            height: scanSize,
          );

          return Stack(
            alignment: Alignment.center,
            children: [
              // Live Camera Preview (hanya QR Code di dalam scanWindow)
              MobileScanner(
                controller: _controller,
                scanWindow: scanWindow,
                onDetect: _onDetect,
                errorBuilder: (context, error) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.videocam_off_outlined,
                            color: Colors.white70,
                            size: 60,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Kamera tidak dapat diakses (${error.errorCode.name}).\nSilakan gunakan opsi pilih foto dari galeri.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70, fontSize: 14),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: _pickFromGallery,
                            icon: const Icon(Icons.photo_library),
                            label: const Text('Pilih Foto QR dari Galeri'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.pureWhite,
                              foregroundColor: AppColors.pitchBlack,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              // Dark overlay with cutout
              ColorFiltered(
                colorFilter: ColorFilter.mode(
                  Colors.black.withValues(alpha: 0.6),
                  BlendMode.srcOut,
                ),
                child: Stack(
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        color: Colors.transparent,
                        backgroundBlendMode: BlendMode.dstOut,
                      ),
                    ),
                    Align(
                      alignment: Alignment.center,
                      child: Container(
                        width: scanSize,
                        height: scanSize,
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Reticle Frame
              Container(
                width: scanSize,
                height: scanSize,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: _warningMessage != null
                        ? Colors.orangeAccent
                        : AppColors.pureWhite.withValues(alpha: 0.8),
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: AnimatedBuilder(
                  animation: _scanAnimation,
                  builder: (context, child) {
                    return Align(
                      alignment: Alignment(0, (_scanAnimation.value * 2) - 1),
                      child: Container(
                        height: 2.5,
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: _warningMessage != null
                              ? Colors.orangeAccent
                              : Colors.greenAccent,
                          boxShadow: [
                            BoxShadow(
                              color: (_warningMessage != null
                                      ? Colors.orangeAccent
                                      : Colors.greenAccent)
                                  .withValues(alpha: 0.8),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              // In-camera warning banner if wrong QR scanned
              if (_warningMessage != null)
                Positioned(
                  top: 24,
                  left: 20,
                  right: 20,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _warningMessage!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Instructions at bottom
              Positioned(
                bottom: 40,
                left: 20,
                right: 20,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Text(
                        'Posisikan stiker QR paket tepat di dalam kotak bidik',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _pickFromGallery,
                        icon: const Icon(Icons.photo_library_outlined, color: Colors.white),
                        label: const Text(
                          'Pilih Foto dari Galeri',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.white54),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              if (_isProcessing)
                Container(
                  color: Colors.black54,
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Colors.white),
                        SizedBox(height: 16),
                        Text(
                          'Memindai kode QR...',
                          style: TextStyle(color: Colors.white, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
