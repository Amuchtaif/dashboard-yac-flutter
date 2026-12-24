/// Result of decoding a QR code from a Web `<video>` frame or image bytes.
class WebQrDecodeResult {
  final String rawValue;

  /// Four corner points `[[x, y], ...]` in source pixel coordinates.
  final List<List<double>> corners;

  const WebQrDecodeResult({
    required this.rawValue,
    this.corners = const [],
  });
}
