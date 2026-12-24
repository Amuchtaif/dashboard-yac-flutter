import 'dart:typed_data';
import 'web_qr_result.dart';

export 'web_qr_result.dart';

/// Stub for non-web platforms; MobileScanner handles frame & QR detection natively.
Future<Uint8List?> captureWebVideoFrame() async => null;

/// Stub for non-web platforms.
Future<WebQrDecodeResult?> decodeQrFromWebVideo() async => null;

/// Stub for non-web platforms.
Future<WebQrDecodeResult?> decodeQrFromWebImageBytes(
  Uint8List bytes,
) async => null;
