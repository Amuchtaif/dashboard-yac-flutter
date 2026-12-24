import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'web_qr_result.dart';

export 'web_qr_result.dart';

@JS('document')
external JSObject get _document;

@JS('window')
external JSObject get _window;

bool _triedHighResUpgrade = false;

/// Recursively searches a DOM node and any open ShadowRoots for an active
/// `<video>` element with non-zero dimensions.
JSObject? _findActiveVideo(JSObject root) {
  final videos =
      root.callMethod('querySelectorAll'.toJS, 'video'.toJS) as JSObject?;
  if (videos != null) {
    final len = (videos['length'] as JSNumber?)?.toDartInt ?? 0;
    for (int i = 0; i < len; i++) {
      final v = videos.callMethod('item'.toJS, i.toJS) as JSObject?;
      if (v == null) continue;
      final vw = (v['videoWidth'] as JSNumber?)?.toDartInt ?? 0;
      final vh = (v['videoHeight'] as JSNumber?)?.toDartInt ?? 0;
      if (vw > 0 && vh > 0) {
        return v;
      }
    }
  }

  final all = root.callMethod('querySelectorAll'.toJS, '*'.toJS) as JSObject?;
  if (all != null) {
    final len = (all['length'] as JSNumber?)?.toDartInt ?? 0;
    for (int i = 0; i < len; i++) {
      final el = all.callMethod('item'.toJS, i.toJS) as JSObject?;
      if (el == null) continue;
      final shadow = el['shadowRoot'] as JSObject?;
      if (shadow != null) {
        final found = _findActiveVideo(shadow);
        if (found != null) return found;
      }
    }
  }
  return null;
}

/// Requests Full HD resolution & continuous autofocus on the active Web camera
/// track (browsers default `getUserMedia({facingMode})` to 640x480 VGA, which
/// makes small 24mm QR codes on A4 LJK sheets blurry).
Future<void> _ensureHighResVideo(JSObject video) async {
  if (_triedHighResUpgrade) return;
  _triedHighResUpgrade = true;
  try {
    final vw = (video['videoWidth'] as JSNumber?)?.toDartInt ?? 0;
    final vh = (video['videoHeight'] as JSNumber?)?.toDartInt ?? 0;
    if (vw >= 1000 || vh >= 1000) return;

    final stream = video['srcObject'] as JSObject?;
    if (stream == null) return;
    final tracks = stream.callMethod('getVideoTracks'.toJS) as JSObject?;
    if (tracks == null) return;
    final tLen = (tracks['length'] as JSNumber?)?.toDartInt ?? 0;
    if (tLen == 0) return;
    final track = tracks.getProperty(0.toJS) as JSObject?;
    if (track == null) return;

    final constraints =
        {
          'width': {'ideal': 1920},
          'height': {'ideal': 1080},
        }.jsify();
    final p = track.callMethod('applyConstraints'.toJS, constraints) as JSPromise?;
    if (p != null) {
      await p.toDart.timeout(
        const Duration(milliseconds: 800),
        onTimeout: () => null,
      );
    }
  } catch (_) {
    // Abaikan jika browser/perangkat menolak applyConstraints
  }
}

/// Captures the current frame from the active HTML5 `<video>` element used by
/// `mobile_scanner` on Flutter Web (including inside Shadow DOM) as JPEG bytes.
Future<Uint8List?> captureWebVideoFrame() async {
  try {
    final activeVideo = _findActiveVideo(_document);
    if (activeVideo == null) return null;
    await _ensureHighResVideo(activeVideo);

    final vw = (activeVideo['videoWidth'] as JSNumber).toDartInt;
    final vh = (activeVideo['videoHeight'] as JSNumber).toDartInt;
    if (vw <= 0 || vh <= 0) return null;

    final canvas =
        _document.callMethod('createElement'.toJS, 'canvas'.toJS) as JSObject;
    canvas['width'] = vw.toJS;
    canvas['height'] = vh.toJS;

    final ctx = canvas.callMethod('getContext'.toJS, '2d'.toJS) as JSObject?;
    if (ctx == null) return null;
    ctx.callMethodVarArgs(
      'drawImage'.toJS,
      [activeVideo, 0.toJS, 0.toJS, vw.toJS, vh.toJS],
    );

    final dataUrl =
        (canvas.callMethod(
                  'toDataURL'.toJS,
                  'image/jpeg'.toJS,
                  0.92.toJS,
                )
                as JSString)
            .toDart;
    final commaIdx = dataUrl.indexOf(',');
    if (commaIdx < 0) return null;
    return base64Decode(dataUrl.substring(commaIdx + 1));
  } catch (_) {
    return null;
  }
}

Future<WebQrDecodeResult?> _tryDecodeCanvas({
  required JSObject source,
  required int sx,
  required int sy,
  required int sw,
  required int sh,
  required int cw,
  required int ch,
}) async {
  final canvas =
      _document.callMethod('createElement'.toJS, 'canvas'.toJS) as JSObject;
  canvas['width'] = cw.toJS;
  canvas['height'] = ch.toJS;
  final ctx =
      canvas.callMethodVarArgs('getContext'.toJS, [
            '2d'.toJS,
            {'willReadFrequently': true}.jsify(),
          ])
          as JSObject?;
  if (ctx == null) return null;

  ctx.callMethodVarArgs('drawImage'.toJS, [
    source,
    sx.toJS,
    sy.toJS,
    sw.toJS,
    sh.toJS,
    0.toJS,
    0.toJS,
    cw.toJS,
    ch.toJS,
  ]);

  final scaleX = sw / cw;
  final scaleY = sh / ch;

  // 1. Native browser BarcodeDetector (Chrome Android, Desktop Chrome/Edge)
  final detectorCtor = _window['BarcodeDetector'];
  if (detectorCtor != null && !detectorCtor.isUndefinedOrNull) {
    try {
      final ctor = detectorCtor as JSFunction;
      final detector = ctor.callAsConstructor<JSObject>(
        {'formats': ['qr_code']}.jsify(),
      );
      final promise =
          detector.callMethod('detect'.toJS, canvas) as JSPromise<JSAny?>;
      final res = await promise.toDart;
      if (res != null && !res.isUndefinedOrNull) {
        final list = res as JSObject;
        final len = (list['length'] as JSNumber?)?.toDartInt ?? 0;
        for (int i = 0; i < len; i++) {
          final item = list.getProperty(i.toJS) as JSObject?;
          if (item == null) continue;
          final raw = (item['rawValue'] as JSString?)?.toDart;
          if (raw != null && raw.startsWith('YAC|')) {
            final corners = <List<double>>[];
            final pts = item['cornerPoints'] as JSObject?;
            if (pts != null) {
              final pLen = (pts['length'] as JSNumber?)?.toDartInt ?? 0;
              for (int j = 0; j < pLen; j++) {
                final pt = pts.getProperty(j.toJS) as JSObject?;
                if (pt == null) continue;
                final px = (pt['x'] as JSNumber?)?.toDartDouble ?? 0.0;
                final py = (pt['y'] as JSNumber?)?.toDartDouble ?? 0.0;
                corners.add([sx + px * scaleX, sy + py * scaleY]);
              }
            }
            return WebQrDecodeResult(rawValue: raw, corners: corners);
          }
        }
      }
    } catch (_) {}
  }

  // 2. Fallback jsQR (Safari iOS, Firefox, older browsers)
  final jsQrFn = _window['jsQR'];
  if (jsQrFn != null && !jsQrFn.isUndefinedOrNull) {
    try {
      final imgData =
          ctx.callMethodVarArgs('getImageData'.toJS, [
                0.toJS,
                0.toJS,
                cw.toJS,
                ch.toJS,
              ])
              as JSObject;
      final data = imgData['data']!;
      final code =
          (jsQrFn as JSFunction).callAsFunction(
                null,
                data,
                cw.toJS,
                ch.toJS,
              )
              as JSObject?;
      if (code != null && !code.isUndefinedOrNull) {
        final raw = (code['data'] as JSString?)?.toDart;
        if (raw != null && raw.startsWith('YAC|')) {
          final corners = <List<double>>[];
          final loc = code['location'] as JSObject?;
          if (loc != null) {
            for (final key in [
              'topLeftCorner',
              'topRightCorner',
              'bottomRightCorner',
              'bottomLeftCorner',
            ]) {
              final pt = loc[key] as JSObject?;
              if (pt == null) continue;
              final px = (pt['x'] as JSNumber?)?.toDartDouble ?? 0.0;
              final py = (pt['y'] as JSNumber?)?.toDartDouble ?? 0.0;
              corners.add([sx + px * scaleX, sy + py * scaleY]);
            }
          }
          return WebQrDecodeResult(rawValue: raw, corners: corners);
        }
      }
    } catch (_) {}
  }

  return null;
}

Future<WebQrDecodeResult?> _decodeFromSource(
  JSObject source,
  int sw,
  int sh,
) async {
  // 1. Scan full frame
  final full = await _tryDecodeCanvas(
    source: source,
    sx: 0,
    sy: 0,
    sw: sw,
    sh: sh,
    cw: sw,
    ch: sh,
  );
  if (full != null) return full;

  // 2. Scan top-half upscaled
  final topH = (sh * 0.52).round().clamp(1, sh);
  final upW = (sw * 1.5).round().clamp(1, 1800);
  final upH = (topH * 1.5).round().clamp(1, 1400);
  final topHalf = await _tryDecodeCanvas(
    source: source,
    sx: 0,
    sy: 0,
    sw: sw,
    sh: topH,
    cw: upW,
    ch: upH,
  );
  if (topHalf != null) return topHalf;

  // 3. Scan top-right quadrant (where LJK QR sits) upscaled 2x
  final trX = (sw * 0.45).round().clamp(0, sw - 1);
  final trW = (sw - trX).clamp(1, sw);
  final trH = (sh * 0.48).round().clamp(1, sh);
  return _tryDecodeCanvas(
    source: source,
    sx: trX,
    sy: 0,
    sw: trW,
    sh: trH,
    cw: (trW * 2).clamp(1, 1400),
    ch: (trH * 2).clamp(1, 1400),
  );
}

/// Decodes an LJK QR code (`YAC|...`) from the active Web `<video>` element.
Future<WebQrDecodeResult?> decodeQrFromWebVideo() async {
  try {
    final activeVideo = _findActiveVideo(_document);
    if (activeVideo == null) return null;
    await _ensureHighResVideo(activeVideo);
    final vw = (activeVideo['videoWidth'] as JSNumber).toDartInt;
    final vh = (activeVideo['videoHeight'] as JSNumber).toDartInt;
    if (vw <= 0 || vh <= 0) return null;
    return await _decodeFromSource(activeVideo, vw, vh);
  } catch (_) {
    return null;
  }
}

/// Decodes an LJK QR code (`YAC|...`) from gallery image bytes on Flutter Web.
Future<WebQrDecodeResult?> decodeQrFromWebImageBytes(Uint8List bytes) async {
  try {
    final b64 = base64Encode(bytes);
    final imgEl =
        _document.callMethod('createElement'.toJS, 'img'.toJS) as JSObject;
    final completer = Completer<bool>();
    imgEl['onload'] =
        (() {
          if (!completer.isCompleted) completer.complete(true);
        }).toJS;
    imgEl['onerror'] =
        (() {
          if (!completer.isCompleted) completer.complete(false);
        }).toJS;
    imgEl['src'] = 'data:image/jpeg;base64,$b64'.toJS;

    final loaded = await completer.future.timeout(
      const Duration(seconds: 3),
      onTimeout: () => false,
    );
    if (!loaded) return null;

    final iw = (imgEl['naturalWidth'] as JSNumber?)?.toDartInt ?? 0;
    final ih = (imgEl['naturalHeight'] as JSNumber?)?.toDartInt ?? 0;
    if (iw <= 0 || ih <= 0) return null;
    return await _decodeFromSource(imgEl, iw, ih);
  } catch (_) {
    return null;
  }
}
