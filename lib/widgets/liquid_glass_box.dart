import 'dart:ui';
import 'package:flutter/material.dart';

/// Liquid Glass container with configurable backdrop blur, saturation,
/// tint opacity, and optical edge refraction (without border outline).
class LiquidGlassBox extends StatefulWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final double blurSigma;
  final double saturation;
  final double tintOpacity;
  final double refractionStrength;

  const LiquidGlassBox({
    super.key,
    required this.child,
    this.borderRadius = 30,
    this.padding,
    this.blurSigma = 5.0,
    this.saturation = 1.94,
    this.tintOpacity = 0.19,
    this.refractionStrength = 0.45,
  });

  @override
  State<LiquidGlassBox> createState() => _LiquidGlassBoxState();
}

class _LiquidGlassBoxState extends State<LiquidGlassBox> {
  static Future<FragmentProgram>? _programFuture;
  final GlobalKey _boxKey = GlobalKey();
  FragmentShader? _shader;
  Offset _lastOrigin = Offset.zero;
  Size _lastSize = Size.zero;

  @override
  void initState() {
    super.initState();
    _initShader();
  }

  Future<void> _initShader() async {
    if (!ImageFilter.isShaderFilterSupported) return;
    try {
      _programFuture ??= FragmentProgram.fromAsset(
        'assets/shaders/liquid_glass.frag',
      );
      final program = await _programFuture!;
      if (!mounted) return;
      final shader = program.fragmentShader();
      shader.setFloat(0, 1.0);
      shader.setFloat(1, 1.0);
      setState(() {
        _shader = shader;
      });
      _scheduleGeometrySync();
    } catch (e) {
      debugPrint('LiquidGlassBox shader load failed: $e');
    }
  }

  void _scheduleGeometrySync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _shader == null) return;
      final renderBox =
          _boxKey.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox == null || !renderBox.hasSize) return;
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final origin = renderBox.localToGlobal(Offset.zero) * dpr;
      final size = renderBox.size * dpr;

      if (origin != _lastOrigin || size != _lastSize) {
        _lastOrigin = origin;
        _lastSize = size;
        _updateShaderUniforms(dpr);
        setState(() {});
      }
    });
  }

  void _updateShaderUniforms(double dpr) {
    final shader = _shader;
    if (shader == null) return;
    shader.setFloat(2, _lastOrigin.dx);
    shader.setFloat(3, _lastOrigin.dy);
    shader.setFloat(4, _lastSize.width > 0 ? _lastSize.width : 300.0);
    shader.setFloat(5, _lastSize.height > 0 ? _lastSize.height : 70.0);
    shader.setFloat(6, widget.borderRadius * dpr);
    shader.setFloat(7, widget.refractionStrength);
    shader.setFloat(8, widget.saturation);
  }

  @override
  void didUpdateWidget(covariant LiquidGlassBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_shader != null) {
      _updateShaderUniforms(MediaQuery.devicePixelRatioOf(context));
    }
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  /// Standard Rec.709 saturation matrix for Skia fallback when shader filter is unavailable.
  List<double> _saturationMatrix(double s) {
    final inv = 1.0 - s;
    final r = 0.2126 * inv;
    final g = 0.7152 * inv;
    final b = 0.0722 * inv;
    return [
      r + s,
      g,
      b,
      0,
      0,
      r,
      g + s,
      b,
      0,
      0,
      r,
      g,
      b + s,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  ImageFilter _buildImageFilter() {
    final blurFilter = ImageFilter.blur(
      sigmaX: widget.blurSigma,
      sigmaY: widget.blurSigma,
    );
    if (_shader != null) {
      return ImageFilter.compose(
        outer: blurFilter,
        inner: ImageFilter.shader(_shader!),
      );
    }
    return ImageFilter.compose(
      outer: blurFilter,
      inner: ColorFilter.matrix(_saturationMatrix(widget.saturation)),
    );
  }

  @override
  Widget build(BuildContext context) {
    _scheduleGeometrySync();

    final tintedChild = ColoredBox(
      color: Colors.white.withValues(alpha: widget.tintOpacity),
      child:
          widget.padding != null
              ? Padding(padding: widget.padding!, child: widget.child)
              : widget.child,
    );

    return CustomPaint(
      key: _boxKey,
      painter: _OuterShadowPainter(borderRadius: widget.borderRadius),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: BackdropFilter(filter: _buildImageFilter(), child: tintedChild),
      ),
    );
  }
}

/// Draws a soft drop shadow strictly outside the glass pill so BackdropFilter
/// never samples its own shadow and remains bright and crystal-clear.
class _OuterShadowPainter extends CustomPainter {
  final double borderRadius;

  const _OuterShadowPainter({required this.borderRadius});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(borderRadius));
    final innerPath = Path()..addRRect(rrect);
    final outerBounds = Path()..addRect(rect.inflate(40));
    final outsideOnly = Path.combine(
      PathOperation.difference,
      outerBounds,
      innerPath,
    );

    canvas.save();
    canvas.clipPath(outsideOnly);
    canvas.drawRRect(
      rrect.shift(const Offset(0, 8)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OuterShadowPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius;
  }
}
