import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/biometric_service.dart';
import 'dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _authService = AuthService();
  final _biometricService = BiometricService();

  late final AnimationController _animController;
  late final Animation<double> _heroFade;
  late final Animation<Offset> _sheetSlide;

  bool _isLoading = false;
  bool _isObscure = true;
  bool _isBiometricSupported = false;
  bool _hasSavedCredentials = false;
  String? _emailError;
  String? _passwordError;
  String? _formError;

  // Institutional Royal Navy Palette
  static const Color _navyDeep = Color(0xFF122354);
  static const Color _primary = Color(0xFF1F3C88);
  static const Color _navyBright = Color(0xFF2B52B8);
  static const Color _primarySoft = Color(0xFFEEF2FF);
  static const Color _inputBg = Color(0xFFF3F6FA);
  static const Color _ink = Color(0xFF0F172A);
  static const Color _inkMuted = Color(0xFF475569);
  static const Color _inkSubtle = Color(0xFF64748B);
  static const Color _inkLight = Color(0xFF94A3B8);
  static const Color _danger = Color(0xFFDC2626);
  static const Color _dangerSoft = Color(0xFFFEF2F2);
  static const Color _dangerInk = Color(0xFF991B1B);

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _heroFade = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _sheetSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    final isSupported = await _biometricService.isDeviceSupported();
    final credentials = await _biometricService.getCredentials();
    if (mounted) {
      setState(() {
        _isBiometricSupported = isSupported;
        _hasSavedCredentials = credentials != null;
      });
    }
  }

  Future<void> _handleLogin() async {
    if (_isLoading) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final String? emailErr = email.isEmpty ? 'Email wajib diisi' : null;
    final String? passErr =
        password.isEmpty ? 'Kata sandi wajib diisi' : null;

    if (emailErr != null || passErr != null) {
      setState(() {
        _emailError = emailErr;
        _passwordError = passErr;
        _formError = null;
      });
      if (emailErr != null) {
        _emailFocus.requestFocus();
      } else {
        _passwordFocus.requestFocus();
      }
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _emailError = null;
      _passwordError = null;
      _formError = null;
    });

    final result = await _authService.login(email, password);

    if (!mounted) return;

    if (result.success) {
      TextInput.finishAutofillContext();
      await _biometricService.saveCredentials(email, password);
      if (!mounted) return;
      setState(() => _isLoading = false);

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const DashboardScreen()),
      );
    } else {
      setState(() {
        _isLoading = false;
        _formError =
            result.message.trim().isNotEmpty
                ? result.message
                : 'Gagal masuk. Periksa email dan kata sandi Anda.';
      });
    }
  }

  Future<void> _handleBiometricLogin() async {
    if (_isLoading || !_hasSavedCredentials) return;

    try {
      final authenticated = await _biometricService.authenticate();
      if (!mounted) return;
      if (authenticated) {
        final credentials = await _biometricService.getCredentials();
        if (credentials != null && mounted) {
          _emailController.text = credentials['email'] ?? '';
          _passwordController.text = credentials['password'] ?? '';
          await _handleLogin();
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _formError = 'Autentikasi biometrik gagal. Silakan masuk manual.';
        });
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration({
    required IconData prefixIcon,
    String? hintText,
    String? errorText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      errorText: errorText,
      hintStyle: GoogleFonts.poppins(color: _inkLight, fontSize: 13.5),
      errorStyle: GoogleFonts.poppins(
        color: _danger,
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
      ),
      prefixIcon: Icon(prefixIcon, size: 20, color: _inkSubtle),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: _inputBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _danger, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _danger, width: 1.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool showBiometricButton =
        _isBiometricSupported && _hasSavedCredentials;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: _primary,
        body: Stack(
          children: [
            // Full-bleed Royal Navy gradient canvas
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_navyDeep, _primary, _navyBright],
                    stops: [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),

            // Architectural Islamic-inspired geometric arcs
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _HeroGeometricPainter()),
              ),
            ),

            // Content layout: Hero top + anchored rounded white sheet bottom
            SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // --- TOP HERO SECTION ---
                            FadeTransition(
                              opacity: _heroFade,
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 480,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      28,
                                      36,
                                      28,
                                      36,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 68,
                                          height: 68,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.18,
                                                ),
                                                blurRadius: 20,
                                                offset: const Offset(0, 8),
                                              ),
                                            ],
                                          ),
                                          child: Image.asset(
                                            'assets/images/logo.png',
                                            fit: BoxFit.contain,
                                            errorBuilder:
                                                (_, __, ___) => Center(
                                                  child: Text(
                                                    'YAC',
                                                    style: GoogleFonts.poppins(
                                                      fontSize: 18,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: _primary,
                                                    ),
                                                  ),
                                                ),
                                          ),
                                        ),
                                        const SizedBox(height: 26),
                                        Text(
                                          'Aplikasi YAC',
                                          style: GoogleFonts.poppins(
                                            fontSize: 30,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                            letterSpacing: -0.6,
                                            height: 1.12,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Yayasan As-Sunnah Cirebon',
                                          style: GoogleFonts.poppins(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w400,
                                            color: Colors.white.withValues(
                                              alpha: 0.78,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            const Spacer(),

                            // --- ANCHORED BOTTOM WHITE SHEET ---
                            SlideTransition(
                              position: _sheetSlide,
                              child: FadeTransition(
                                opacity: _heroFade,
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 480,
                                    ),
                                    child: Container(
                                      width: double.infinity,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(32),
                                            ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.14,
                                            ),
                                            blurRadius: 30,
                                            offset: const Offset(0, -6),
                                          ),
                                        ],
                                      ),
                                      padding: EdgeInsets.fromLTRB(
                                        26,
                                        28,
                                        26,
                                        24 + bottomInset,
                                      ),
                                      child: AutofillGroup(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Masuk',
                                              style: GoogleFonts.poppins(
                                                fontSize: 22,
                                                fontWeight: FontWeight.w700,
                                                color: _ink,
                                                letterSpacing: -0.3,
                                              ),
                                            ),
                                            const SizedBox(height: 20),

                                            if (_formError != null) ...[
                                              Container(
                                                width: double.infinity,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 11,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: _dangerSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                ),
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    const Padding(
                                                      padding: EdgeInsets.only(
                                                        top: 1,
                                                      ),
                                                      child: Icon(
                                                        Icons
                                                            .error_outline_rounded,
                                                        size: 16,
                                                        color: _danger,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        _formError!,
                                                        style:
                                                            GoogleFonts.poppins(
                                                              fontSize: 12,
                                                              color: _dangerInk,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                              height: 1.35,
                                                            ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 16),
                                            ],

                                            // Email
                                            Text(
                                              'Email',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: _inkMuted,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            TextFormField(
                                              controller: _emailController,
                                              focusNode: _emailFocus,
                                              keyboardType:
                                                  TextInputType.emailAddress,
                                              textInputAction:
                                                  TextInputAction.next,
                                              autocorrect: false,
                                              enableSuggestions: false,
                                              autofillHints: const [
                                                AutofillHints.email,
                                                AutofillHints.username,
                                              ],
                                              onChanged: (_) {
                                                if (_emailError != null ||
                                                    _formError != null) {
                                                  setState(() {
                                                    _emailError = null;
                                                    _formError = null;
                                                  });
                                                }
                                              },
                                              style: GoogleFonts.poppins(
                                                fontSize: 14,
                                                color: _ink,
                                              ),
                                              decoration: _inputDecoration(
                                                prefixIcon:
                                                    Icons.mail_outline_rounded,
                                                hintText: 'nama@email.com',
                                                errorText: _emailError,
                                              ),
                                            ),
                                            const SizedBox(height: 16),

                                            // Password
                                            Text(
                                              'Kata Sandi',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: _inkMuted,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            TextFormField(
                                              controller: _passwordController,
                                              focusNode: _passwordFocus,
                                              obscureText: _isObscure,
                                              textInputAction:
                                                  TextInputAction.done,
                                              autofillHints: const [
                                                AutofillHints.password,
                                              ],
                                              onFieldSubmitted:
                                                  (_) => _handleLogin(),
                                              onChanged: (_) {
                                                if (_passwordError != null ||
                                                    _formError != null) {
                                                  setState(() {
                                                    _passwordError = null;
                                                    _formError = null;
                                                  });
                                                }
                                              },
                                              style: GoogleFonts.poppins(
                                                fontSize: 14,
                                                color: _ink,
                                              ),
                                              decoration: _inputDecoration(
                                                prefixIcon:
                                                    Icons.lock_outline_rounded,
                                                errorText: _passwordError,
                                                suffixIcon: IconButton(
                                                  tooltip:
                                                      _isObscure
                                                          ? 'Tampilkan kata sandi'
                                                          : 'Sembunyikan kata sandi',
                                                  icon: Icon(
                                                    _isObscure
                                                        ? Icons
                                                            .visibility_outlined
                                                        : Icons
                                                            .visibility_off_outlined,
                                                    size: 20,
                                                    color: _inkSubtle,
                                                  ),
                                                  onPressed: () {
                                                    setState(() {
                                                      _isObscure = !_isObscure;
                                                    });
                                                  },
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 26),

                                            // Action Row
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Container(
                                                    height: 54,
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            16,
                                                          ),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: _primary
                                                              .withValues(
                                                                alpha: 0.28,
                                                              ),
                                                          blurRadius: 18,
                                                          offset: const Offset(
                                                            0,
                                                            8,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    child: ElevatedButton(
                                                      onPressed:
                                                          _isLoading
                                                              ? null
                                                              : _handleLogin,
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor:
                                                            _primary,
                                                        disabledBackgroundColor:
                                                            _primary.withValues(
                                                              alpha: 0.72,
                                                            ),
                                                        foregroundColor:
                                                            Colors.white,
                                                        elevation: 0,
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                16,
                                                              ),
                                                        ),
                                                      ),
                                                      child:
                                                          _isLoading
                                                              ? const SizedBox(
                                                                height: 20,
                                                                width: 20,
                                                                child:
                                                                    CircularProgressIndicator(
                                                                      strokeWidth:
                                                                          2.2,
                                                                      color:
                                                                          Colors
                                                                              .white,
                                                                    ),
                                                              )
                                                              : Text(
                                                                'Masuk',
                                                                style: GoogleFonts.poppins(
                                                                  fontSize: 15,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                ),
                                                              ),
                                                    ),
                                                  ),
                                                ),
                                                if (showBiometricButton) ...[
                                                  const SizedBox(width: 12),
                                                  SizedBox(
                                                    width: 54,
                                                    height: 54,
                                                    child: Material(
                                                      color: _primarySoft,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            16,
                                                          ),
                                                      child: InkWell(
                                                        onTap:
                                                            _isLoading
                                                                ? null
                                                                : _handleBiometricLogin,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              16,
                                                            ),
                                                        child: Tooltip(
                                                          message:
                                                              'Masuk dengan biometrik',
                                                          child: const Icon(
                                                            Icons
                                                                .fingerprint_rounded,
                                                            size: 27,
                                                            color: _primary,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroGeometricPainter extends CustomPainter {
  const _HeroGeometricPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.92, size.height * 0.14);

    final ringPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.08);

    // Subtle concentric architectural arcs
    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(center, 70.0 * i, ringPaint);
    }

    // Soft rotated eight-point star outline (classic Islamic geometry accent)
    final starCenter = Offset(size.width * 0.86, size.height * 0.2);
    final starPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = Colors.white.withValues(alpha: 0.07);

    const side = 110.0;
    for (final angle in [0.0, math.pi / 4]) {
      canvas.save();
      canvas.translate(starCenter.dx, starCenter.dy);
      canvas.rotate(angle);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: side, height: side),
        starPaint,
      );
      canvas.restore();
    }

    // Subtle warm light orb
    final glowRect = Rect.fromCircle(center: center, radius: 180);
    final glowPaint =
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFF93C5FD).withValues(alpha: 0.16),
              const Color(0xFF93C5FD).withValues(alpha: 0.0),
            ],
          ).createShader(glowRect);
    canvas.drawCircle(center, 180, glowPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
