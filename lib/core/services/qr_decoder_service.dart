import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';
import 'package:zxing2/zxing2.dart';

class QrDecoderService {
  /// Decode QR code from raw image bytes in pure Dart.
  /// 100% cross-platform (Windows Desktop, Web, Android, iOS, macOS, Linux).
  static String? decodeFromBytes(Uint8List bytes) {
    try {
      img.Image? image = img.decodeImage(bytes);
      if (image == null) return null;

      // Resize jika resolusi terlalu raksasa (misal foto 12MP HP) agar cepat & akurat
      if (image.width > 1200 || image.height > 1200) {
        if (image.width > image.height) {
          image = img.copyResize(image, width: 1200);
        } else {
          image = img.copyResize(image, height: 1200);
        }
      }

      final source = RGBLuminanceSource(
        image.width,
        image.height,
        image
            .convert(numChannels: 4)
            .getBytes(order: img.ChannelOrder.bgra)
            .buffer
            .asInt32List(),
      );

      final reader = QRCodeReader();
      final hints = DecodeHints()..put(DecodeHintType.tryHarder, true);

      // 1. Coba HybridBinarizer (standar untuk kebanyakan pencahayaan)
      try {
        final bitmap = BinaryBitmap(HybridBinarizer(source));
        final result = reader.decode(bitmap, hints: hints);
        if (result.text.isNotEmpty) return result.text;
      } catch (_) {}

      // 2. Coba GlobalHistogramBinarizer (bagus untuk pencahayaan merata/screenshot)
      try {
        final bitmap = BinaryBitmap(GlobalHistogramBinarizer(source));
        final result = reader.decode(bitmap, hints: hints);
        if (result.text.isNotEmpty) return result.text;
      } catch (_) {}

      // 3. Coba Inverted Source (untuk QR dark mode / latar belakang gelap)
      try {
        final invertedSource = InvertedLuminanceSource(source);
        final bitmap = BinaryBitmap(HybridBinarizer(invertedSource));
        final result = reader.decode(bitmap, hints: hints);
        if (result.text.isNotEmpty) return result.text;
      } catch (_) {}

      return null;
    } catch (_) {
      return null;
    }
  }
}
