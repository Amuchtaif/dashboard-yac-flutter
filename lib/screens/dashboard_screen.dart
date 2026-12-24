import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:math' as math;
import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'profile_screen.dart';
import 'main_permit_screen.dart';
import 'qibla_screen.dart';
import 'quran_list_screen.dart';
import 'dzikir_doa_screen.dart';
import 'assunnah_tv_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'meeting_list_screen.dart';
import 'package:provider/provider.dart';
import '../providers/tahfidz_provider.dart';

import '../services/notification_service.dart';
import '../services/permission_service.dart';
import '../services/offline_sync_service.dart';
import '../widgets/notification_popup_dialog.dart';
import '../widgets/attendance_success_dialog.dart';
import '../widgets/offline_sync_banner.dart';
import '../widgets/liquid_glass_box.dart';
import '../services/app_update_service.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../config/api_config.dart';
import '../core/api_constants.dart';
import 'inventory_category_screen.dart';
import 'payroll_history_screen.dart';
import 'tahfidz/absensi_tahfidz_screen.dart';
import 'tahfidz/absensi_pengampu_screen.dart';
import 'tahfidz/baseline_tahfidz_screen.dart';
import 'tahfidz/catatan_setoran_screen.dart';
import 'tahfidz/profil_santri_screen.dart';
import 'tahfidz/penilaian_tahfidz_screen.dart';
import 'tahfidz/dashboard_tahfidz_pimpinan_screen.dart';
import 'teaching_schedule_screen.dart';
import 'rpp_screen.dart';
import 'kabid/data_presensi_screen.dart';
import 'kabid/rekap_absensi_screen.dart';
import 'kabid/absensi_manual_screen.dart';

import 'kesantrian/absensi_asrama_screen.dart';
import 'kesantrian/absensi_makan_screen.dart';
import 'kesantrian/pelanggaran_screen.dart';
import 'kesantrian/kepulangan_screen.dart';
import 'kesantrian/izin_santri_screen.dart';
import 'absensi_makan_pendidikan_screen.dart';
import 'meal_monitoring_pimpinan_screen.dart';
import 'student_activity/student_activity_list_screen.dart';
import 'class_list_screen.dart';
import '../services/attendance_service.dart';
import '../models/location_model.dart';
import '../utils/access_control.dart';
import 'subject_list_screen.dart';
import 'student_data_screen.dart';
import 'academic_calendar_screen.dart';
import 'teacher_data_screen.dart';
import 'assignment_screen.dart';
import 'task_detail_screen.dart';
import 'performance_screen.dart';
import 'news_screen.dart';
import 'attendance_recap_screen.dart';
import 'shift_swap_screen.dart';
import '../services/news_service.dart';
import '../models/news_model.dart';
import 'student_grading_screen.dart';
import 'exam_scanner/exam_package_list_screen.dart';
import 'news_detail_screen.dart';
import 'self_attendance_recap_screen.dart';
import 'work_report_screen.dart';
import 'feedback/suggestion_feedback_screen.dart';
import 'homeroom/student_attendance_screen.dart';
import 'homeroom/journal_recap_screen.dart';
import 'homeroom/grade_recap_screen.dart';
import 'homeroom/subject_attendance_screen.dart';
import '../services/permit_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  // Fungsi untuk ambil token & kirim ke PHP
  Future<void> _updateMyToken() async {
    if (kIsWeb) return;
    try {
      // 1. Minta Izin Notifikasi (Wajib untuk Android 13+)
      FirebaseMessaging messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);

      // 2. Ambil Token Unik HP ini
      String? token = await messaging.getToken();

      if (token == null) {
        debugPrint("Gagal mengambil FCM Token");
        return;
      }

      debugPrint("FCM Token Saya: $token"); // Debug: Lihat di console

      // 3. Ambil User ID dari SharedPrefs
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? userId = prefs.getInt('userId');

      if (userId != null) {
        String appVersion = '1.0.0';
        int buildNumber = 1;
        try {
          final info = await PackageInfo.fromPlatform();
          appVersion = info.version;
          buildNumber = int.tryParse(info.buildNumber) ?? 1;
        } catch (_) {}

        // 4. Kirim ke API PHP beserta versi aplikasi
        var url = Uri.parse("$baseUrl/update_fcm_token.php");

        var response = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            "user_id": userId.toString(),
            "fcm_token": token,
            "app_version": appVersion,
            "build_number": buildNumber,
          }),
        );

        debugPrint("Update Token Status: ${response.body}");

        _tokenRefreshSubscription ??= messaging.onTokenRefresh.listen((
          newToken,
        ) async {
          try {
            await http.post(
              url,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                "user_id": userId.toString(),
                "fcm_token": newToken,
                "app_version": appVersion,
                "build_number": buildNumber,
              }),
            );
          } catch (e) {
            debugPrint("Error sync refreshed token: $e");
          }
        });
      }
    } catch (e) {
      debugPrint("Error update token: $e");
    }
  }

  int _currentIndex = 0;

  // --- VARIABLES STATE ---
  String _fullName = 'Loading...';
  String _unitName = '';
  String _divisionName = '';
  String _positionName = '';
  String _profilePhoto = '';
  String _userId = "";
  String _currentAddress = "Mencari lokasi...";
  Position? _currentPosition;

  // Data Dashboard
  String _attendanceStatus = "BELUM_ABSEN";
  String _timeIn = "-";
  String _timeOut = "-";
  String _todaySchedule = "Loading...";
  List<dynamic> _recentActivities = [];
  bool _isKoordinator = false;
  bool _isLoadingActivity = false;
  bool _isSwapped = false;
  String? _swapPartnerName;
  bool _canApprovePermits = false;
  bool _isWaliKelas = false;
  int _positionLevel = 99;
  bool _isSubmittingAttendance = false;

  StreamSubscription<RemoteMessage>? _fcmSubscription;
  StreamSubscription<String?>? _notificationSubscription;
  StreamSubscription<List<dynamic>>? _notificationsListSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;
  final Set<String> _shownPopupNotificationIds = {};
  bool _isPopupOpen = false;

  final String baseUrl = ApiConfig.baseUrl;
  List<LocationModel> _locations = [];
  List<News> _newsList = [];
  bool _isLoadingNews = false;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fcmSubscription?.cancel();
    _notificationSubscription?.cancel();
    _notificationsListSubscription?.cancel();
    _tokenRefreshSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && !kIsWeb && mounted) {
      NotificationService().fetchNow();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUserData();
    _updateMyToken();

    // 1. Init Notification Service FIRST (must be before any showLocalNotification calls)
    _initNotifications();
    _fetchCurrentLocation();
    _checkAppUpdate();
  }

  void _checkAppUpdate() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateService().checkAppUpdate(context);
      }
    });
  }

  Future<void> _initNotifications() async {
    if (kIsWeb) return;
    // Initialize local notification plugin FIRST
    await NotificationService().init();
    debugPrint("âœ… NotificationService initialized");

    // 2. Setup Interacted Message (Click handler for terminated/background)
    setupInteractedMessage();

    // 3. Foreground Message Handler
    _fcmSubscription = FirebaseMessaging.onMessage.listen((
      RemoteMessage message,
    ) {
      debugPrint("ðŸ”¥ FOREGROUND NOTIF RECEIVED!");
      debugPrint("Data: ${message.data}");

      // âš ï¸ SILENT CHECK: Don't show local notification if it's a maintenance type
      final String? type = message.data['type'];
      if (type == 'maintenance' || type == 'app_status') {
        debugPrint(
          "ðŸ”‡ Maintenance message detected, skipping local notification display.",
        );
        return; // ABSOLUTELY STOP HERE for maintenance messages
      }

      // Prepare payload with title/body included if they exist in notification
      Map<String, dynamic> payloadData = Map.from(message.data);
      if (message.notification != null) {
        payloadData['title'] = message.notification!.title;
        payloadData['body'] = message.notification!.body;
      }

      if (!mounted) return;

      final notifTitle =
          message.notification?.title ??
          message.data['title'] ??
          'Notifikasi Baru';
      final notifBody =
          message.notification?.body ?? message.data['body'] ?? '';
      final notifId = message.messageId ?? message.hashCode.toString();

      debugPrint(
        "🔔 Showing local notification via NotificationService: $notifTitle",
      );
      NotificationService().showLocalNotification(
        id: notifId,
        title: notifTitle,
        body: notifBody,
        payload: jsonEncode(payloadData),
      );

      // Immediately refresh badge count so bell icon updates in real-time
      NotificationService().refreshBadge();
    });

    // 4. Listen to Local Notification Taps
    _notificationSubscription = NotificationService().selectNotificationStream
        .listen((String? payload) {
          if (payload != null) {
            debugPrint("ðŸ”” Local Notification Tapped! Payload: $payload");
            try {
              final Map<String, dynamic> data = jsonDecode(payload);
              _handleNavigationData(data);
            } catch (e) {
              debugPrint("Error parsing payload: $e");
            }
          }
        });

    // 5. Start Polling (fetch from API every 5m)
    NotificationService().startPolling();

    // 6. Listen to incoming notifications stream to trigger popup
    _notificationsListSubscription = NotificationService().notificationsStream
        .listen((notifications) {
          _checkAndShowNotificationPopup(notifications);
        });

    // 7. Initial check after dashboard loads
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) {
        _checkAndShowNotificationPopup();
      }
    });

    _fetchLocations();
  }

  Future<void> _fetchLocations() async {
    _locations = await AttendanceService().getLocations();
    if (mounted) setState(() {});
  }

  Future<void> _checkAndShowNotificationPopup([
    List<dynamic>? fetchedNotifs,
  ]) async {
    if (!mounted || _isPopupOpen) return;

    List<dynamic> notifs = fetchedNotifs ?? [];
    if (fetchedNotifs == null) {
      try {
        notifs = await NotificationService().getNotifications();
      } catch (e) {
        debugPrint("Error fetching notifications for popup: $e");
        return;
      }
    }

    if (!mounted || _isPopupOpen || notifs.isEmpty) return;

    // Filter unshown notifications
    final unshownNotifs =
        notifs.where((n) {
          final id = n['id']?.toString() ?? '';
          return id.isNotEmpty && !_shownPopupNotificationIds.contains(id);
        }).toList();

    if (unshownNotifs.isEmpty) return;

    // Record as shown
    for (var n in unshownNotifs) {
      final id = n['id']?.toString();
      if (id != null && id.isNotEmpty) {
        _shownPopupNotificationIds.add(id);
      }
    }

    _isPopupOpen = true;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return NotificationPopupDialog(
          notifications: notifs,
          onNotificationTap: (notif) {
            handleNotificationNavigation(
              context,
              notif,
              onSwitchTab: (tabIndex) {
                if (mounted) {
                  setState(() => _currentIndex = tabIndex);
                }
              },
            );
          },
          onViewAll: () {
            showAppNotificationSheet(
              context,
              onSwitchTab: (tabIndex) {
                if (mounted) {
                  setState(() => _currentIndex = tabIndex);
                }
              },
            );
          },
          onDismiss: () {},
        );
      },
    ).then((_) {
      _isPopupOpen = false;
    });
  }

  // --- LOGIC: HANDLE NOTIFICATION CLICK ---
  Future<void> setupInteractedMessage() async {
    if (kIsWeb) return;
    // 1. App from Terminated State
    RemoteMessage? initialMessage =
        await FirebaseMessaging.instance.getInitialMessage();

    if (initialMessage != null) {
      _handleNavigationData(initialMessage.data);
    }

    // 2. App from Background State
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleNavigationData(message.data);
    });
  }

  void _handleNavigationData(Map<String, dynamic> data) {
    debugPrint("🚀 Handling Navigation Data: $data");
    if (!mounted) return;
    handleNotificationNavigation(
      context,
      data,
      onSwitchTab: (tabIndex) {
        if (mounted) {
          setState(() => _currentIndex = tabIndex);
        }
      },
    );
  }

  Future<void> _fetchCurrentLocation() async {
    try {
      Position position = await _determinePosition();
      if (!mounted) return;
      setState(() {
        _currentPosition = position;
      });

      final url = Uri.parse(
        "https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}&zoom=18&addressdetails=1",
      );
      final response = await http
          .get(url, headers: {'User-Agent': 'DashboardApp/1.0'})
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 && mounted) {
        final data = jsonDecode(response.body);
        setState(() {
          _currentAddress = data['display_name'] ?? "Alamat tidak ditemukan";
        });
      }
    } catch (e) {
      debugPrint("Error fetching location: $e");
      if (mounted) {
        setState(() {
          _currentAddress = "Gagal memuat alamat. Pastikan GPS aktif.";
        });
      }
    }
  }

  // --- LOGIC 1: LOAD USER DATA ---
  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // Force sync with disk to get latest update
    if (!mounted) return;

    // Muat hak akses dari cache lokal terlebih dahulu (0ms instant)
    await PermissionService().loadFromCache();

    setState(() {
      _fullName = prefs.getString('fullName') ?? 'User';
      _unitName = prefs.getString('unitName') ?? '';
      _divisionName = prefs.getString('divisionName') ?? '';
      _positionName = prefs.getString('positionName') ?? '';
      _profilePhoto = prefs.getString('profilePhoto') ?? '';
      _positionLevel = prefs.getInt('positionLevel') ?? 99;
      int id =
          prefs.getInt('user_id') ??
          prefs.getInt('userId') ??
          0; // Try both keys
      _userId = id.toString();
      _canApprovePermits = PermissionService().canApprovePermits;
      _isWaliKelas = PermissionService().isWaliKelas;
    });

    // Fetch news regardless of userId for general feed
    _fetchNewsData();

    if (_userId != "0") {
      // Parallel requests for permissions and dashboard data
      Future.wait([
        PermissionService().fetchPermissions(int.parse(_userId)).then((_) {
          if (mounted) {
            setState(() {
              _canApprovePermits = PermissionService().canApprovePermits;
              _isWaliKelas = PermissionService().isWaliKelas;
            });
          }
        }),
        _fetchDashboardData(),
      ]);
    }
  }

  Future<void> _fetchNewsData() async {
    if (!mounted) return;
    setState(() => _isLoadingNews = true);
    try {
      final news = await NewsService().getNews();
      if (mounted) {
        setState(() {
          _newsList = news;
          _isLoadingNews = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching news: $e");
      if (mounted) setState(() => _isLoadingNews = false);
    }
  }

  // --- LOGIC 2: FETCH ALL DATA ---
  Future<void> _fetchDashboardData() async {
    if (!mounted) return;
    setState(() => _isLoadingActivity = true);

    // Pastikan nama file PHP sesuai dengan yang kita buat: get_dashboard.php
    final url = "$baseUrl/get_dashboard_data.php?user_id=$_userId";

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['success'] == true && mounted) {
          // Cache data dashboard untuk offline
          OfflineSyncService().saveCache('dashboard_summary_$_userId', data);
          OfflineSyncService().precacheMasterData(_userId);

          setState(() {
            // 1. Status
            _attendanceStatus = data['status_absensi'] ?? "BELUM_ABSEN";

            // 2. Jadwal
            _todaySchedule = data['today_schedule'] ?? "Tidak Ada Jadwal";

            // 3. Data Jam Absen Hari Ini (Safety Check)
            if (data['data_hari_ini'] != null && data['data_hari_ini'] is Map) {
              _timeIn = data['data_hari_ini']['time_in'] ?? "-";
              _timeOut = data['data_hari_ini']['time_out'] ?? "-";
            } else {
              _timeIn = "-";
              _timeOut = "-";
            }

            // 4. History
            _recentActivities = data['history'] ?? [];

            // 5. Swap Info
            _isSwapped = data['is_swapped'] == true;
            _swapPartnerName = data['swap_partner_name'];

            // 6. Check Koordinator
            _isKoordinator =
                data['user_profile']?['is_koordinator'] == 1 ||
                data['user_profile']?['is_koordinator'] == true ||
                data['user_profile']?['is_koordinator'] == "1" ||
                _positionName.toLowerCase().contains('koordinator');
          });
        }
      } else {
        debugPrint("Server Error: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("Error Fetch Dashboard (checking offline cache): $e");
      final cached = await OfflineSyncService().getCache(
        'dashboard_summary_$_userId',
      );
      if (cached != null && cached is Map && mounted) {
        final data = Map<String, dynamic>.from(cached);
        setState(() {
          _attendanceStatus = data['status_absensi'] ?? "BELUM_ABSEN";
          _todaySchedule = data['today_schedule'] ?? "Tidak Ada Jadwal";
          if (data['data_hari_ini'] != null && data['data_hari_ini'] is Map) {
            _timeIn = data['data_hari_ini']['time_in'] ?? "-";
            _timeOut = data['data_hari_ini']['time_out'] ?? "-";
          }
          _recentActivities = data['history'] ?? [];
          _isSwapped = data['is_swapped'] == true;
          _swapPartnerName = data['swap_partner_name'];
          _isKoordinator =
              data['user_profile']?['is_koordinator'] == 1 ||
              data['user_profile']?['is_koordinator'] == true ||
              data['user_profile']?['is_koordinator'] == "1" ||
              _positionName.toLowerCase().contains('koordinator');
        });
      }
    } finally {
      if (mounted) setState(() => _isLoadingActivity = false);
    }
  }

  // --- LOGIC 3: EKSEKUSI ABSEN ---
  Future<void> _handleAttendance() async {
    if (_isSubmittingAttendance) return;
    if (_attendanceStatus == "SELESAI") return;

    // --- INTEGRASI IZIN ---
    if (_attendanceStatus == "BELUM_ABSEN") {
      final hasPermit = await PermitService().hasApprovedFullDayPermitToday(
        int.parse(_userId),
      );
      if (!mounted) return;
      if (hasPermit) {
        _showErrorDialog(
          "Anda tidak dapat melakukan absensi masuk karena hari ini Anda tercatat sedang izin yang telah disetujui.",
        );
        return;
      }
    }

    if (_attendanceStatus == "BELUM_ABSEN" ||
        _attendanceStatus == "SUDAH_MASUK") {
      if (_locations.isEmpty) {
        await _fetchLocations();
        if (!mounted) return;
      }

      if (_locations.isEmpty) {
        _showSnackBar(
          message: "Data lokasi kantor tidak tersedia",
          isError: true,
        );
        return;
      }

      if (_locations.length == 1) {
        _handleAttendanceWithGPS(_locations.first);
      } else {
        _showLocationPicker();
      }
    }
  }

  Future<void> _handleAttendanceWithGPS(LocationModel location) async {
    if (_isSubmittingAttendance) return;
    setState(() => _isSubmittingAttendance = true);
    // Ambil GPS & Cek Mock
    Position? position;
    try {
      position = await _determinePosition();
      if (!mounted) return;

      if (position.isMocked) {
        _showInvalidLocationDialog();
        return;
      }

      if (_attendanceStatus == "BELUM_ABSEN") {
        await _executeCheckIn(location, position);
      } else {
        await _executeCheckOut(position);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      _showSnackBar(message: "Gagal ambil lokasi: $e", isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSubmittingAttendance = false);
      } else {
        _isSubmittingAttendance = false;
      }
    }
  }

  void _showInvalidLocationDialog() {
    _showSmoothDialog(
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          "Lokasi Tidak Valid",
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: Text(
          "Mock location (GPS Palsu) terdeteksi. Silakan matikan aplikasi Fake GPS Anda untuk melanjutkan absensi.",
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              "OK",
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _executeCheckIn(
    LocationModel location,
    Position position,
  ) async {
    try {
      final result = await AttendanceService().checkIn(
        userId: int.parse(_userId),
        locationId: location.id,
        lat: position.latitude,
        lng: position.longitude,
      );

      if (!mounted) return;

      if (result['success'] == true || result['status'] == true) {
        _fetchDashboardData();
        if (mounted) {
          await showDialog(
            context: context,
            barrierDismissible: false,
            barrierColor: Colors.black.withValues(alpha: 0.65),
            builder:
                (ctx) => AttendanceSuccessDialog(
                  type: 'IN',
                  message:
                      result['message'] ??
                      'Anda berhasil melakukan absensi masuk',
                ),
          );
        }
        _fetchDashboardData();
      } else {
        _showErrorDialog(result['message'] ?? "Gagal melakukan absensi");
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      _showSnackBar(message: "Kesalahan jaringan: $e", isError: true);
    }
  }

  Future<void> _executeCheckOut(Position position) async {
    try {
      final result = await AttendanceService().checkOut(
        userId: int.parse(_userId),
        lat: position.latitude,
        lng: position.longitude,
      );

      if (!mounted) return;

      if (result['success'] == true || result['status'] == true) {
        _fetchDashboardData();
        if (mounted) {
          await showDialog(
            context: context,
            barrierDismissible: false,
            barrierColor: Colors.black.withValues(alpha: 0.65),
            builder:
                (ctx) => AttendanceSuccessDialog(
                  type: 'OUT',
                  message:
                      result['message'] ??
                      'Anda berhasil melakukan absensi pulang',
                ),
          );
        }
        _fetchDashboardData();
      } else {
        _showErrorDialog(result['message'] ?? "Gagal melakukan absensi");
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      _showSnackBar(message: "Kesalahan jaringan: $e", isError: true);
    }
  }

  void _showErrorDialog(String message) {
    _showSmoothDialog(
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          "Informasi",
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: Text(message, style: GoogleFonts.poppins()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              "Tutup",
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  void _showSmoothDialog({required Widget child}) {
    showDialog(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) => child,
    );
  }

  void _showLocationPicker() {
    _showSmoothDialog(child: _buildLocationPickerContent(context));
  }

  Widget _buildLocationPickerContent(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 400),
        padding: const EdgeInsets.symmetric(vertical: 30),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 30,
              offset: const Offset(0, 15),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.blue.shade400, Colors.blue.shade700],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withValues(alpha: 0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(
                Icons.location_on_rounded,
                size: 36,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "Pilih Lokasi Kantor",
              style: GoogleFonts.outfit(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 28),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.45,
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _locations.length,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemBuilder: (context, index) {
                    final loc = _locations[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(context);
                            _handleAttendanceWithGPS(loc);
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.blue.withValues(alpha: 0.1),
                                width: 1.5,
                              ),
                              color: Colors.blue.withValues(alpha: 0.02),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                    Icons.business_rounded,
                                    size: 22,
                                    color: Colors.blue,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        loc.name,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: Colors.black87,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        loc.address.isNotEmpty
                                            ? loc.address
                                            : "Ketuk untuk memilih lokasi ini",
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          color: Colors.grey.shade500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 14,
                                  color: Colors.grey.shade300,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                "Kembali",
                style: GoogleFonts.poppins(
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSnackBar({required String message, bool isError = false}) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // --- GPS HELPER ---
  Future<Position> _determinePosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return Future.error('GPS mati. Mohon nyalakan GPS.');

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Izin lokasi ditolak.');
      }
    }
    if (permission == LocationPermission.deniedForever) {
      return Future.error('Izin lokasi ditolak permanen.');
    }

    try {
      // Mencoba mengambil lokasi dengan akurasi tinggi dan timeout yang lebih lama (30 detik)
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 30),
      );
    } catch (e) {
      // Jika akurasi tinggi gagal/timeout, coba dengan akurasi medium
      try {
        return await Geolocator.getCurrentPosition(
          desiredAccuracy:
              LocationAccuracy.medium, // Lebih cepat mengunci lokasi
          timeLimit: const Duration(seconds: 15),
        );
      } catch (e2) {
        // Sebagai upaya terakhir, coba ambil lokasi terakhir yang diketahui
        Position? lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) {
          return lastKnown;
        }
        // Jika semua gagal, baru lemparkan error original
        return Future.error(
          'Gagal mendapatkan lokasi GPS. Mohon pastikan Anda berada di area terbuka dan coba lagi.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // List Halaman untuk Bottom Navigation
    final List<Widget> pages = [
      HomeTab(
        key: ValueKey('home_tab_$_profilePhoto'),
        fullName: _fullName,
        unitName: _unitName,
        deptName: _divisionName,
        positionName: _positionName,
        recentActivities: _recentActivities,
        isLoading: _isLoadingActivity,
        onAttendanceTap: _handleAttendance,
        attendanceStatus: _attendanceStatus,
        timeIn: _timeIn,
        timeOut: _timeOut,
        todaySchedule: _todaySchedule,
        isKoordinator: _isKoordinator,
        profilePhoto: _profilePhoto,
        newsList: _newsList,
        isLoadingNews: _isLoadingNews,
        isSwapped: _isSwapped,
        swapPartnerName: _swapPartnerName,
        canApprovePermits: _canApprovePermits,
        isWaliKelas: _isWaliKelas,
        isSubmittingAttendance: _isSubmittingAttendance,
        positionLevel: _positionLevel,
        currentAddress: _currentAddress,
        currentPosition: _currentPosition,
        onRefresh: () async {
          await _fetchDashboardData();
          await _fetchNewsData();
          await _fetchCurrentLocation();
        },
        onSeeAllNews: () {
          setState(() {
            _currentIndex = 1;
          });
        },
      ),
      const NewsScreen(),
      const PerformanceScreen(),
      const ProfileScreen(), // Pastikan import sudah benar
    ];

    // menu bottom bar
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F5),
        extendBody: true, // Allow body to go behind bottom bar
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          switchInCurve: Curves.fastOutSlowIn,
          switchOutCurve: Curves.fastOutSlowIn,
          transitionBuilder: (Widget child, Animation<double> animation) {
            // Modern Scale + Fade Transition
            return FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1.0).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.fastOutSlowIn,
                  ),
                ),
                child: child,
              ),
            );
          },
          layoutBuilder: (currentChild, previousChildren) {
            // Ensures correct stacking order during transition
            return Stack(
              alignment: Alignment.center,
              children: <Widget>[
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            );
          },
          child: KeyedSubtree(
            key: ValueKey<int>(_currentIndex),
            child: pages[_currentIndex],
          ),
        ),
        bottomNavigationBar: Padding(
          padding: EdgeInsets.fromLTRB(
            17,
            0,
            17,
            math.max(20.0, MediaQuery.paddingOf(context).bottom + 10.0),
          ),
          child: LiquidGlassBox(
            borderRadius: 30,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
            child: SizedBox(
              height: 54,
              child: Stack(
                children: [
                  // Sliding liquid capsule indicator with ease animation
                  Positioned.fill(
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 340),
                      curve: Curves.easeInOutCubic,
                      alignment: Alignment(
                        -1.0 + (_currentIndex * 2.0 / 3.0),
                        0.0,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: 0.25,
                        heightFactor: 1.0,
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            color: Colors.white.withValues(alpha: 0.50),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFF2B83F6,
                                ).withValues(alpha: 0.14),
                                blurRadius: 12,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _buildNavItem(Icons.home_rounded, "Beranda", 0),
                      ),
                      Expanded(
                        child: _buildNavItem(
                          Icons.menu_book_rounded,
                          "Berita",
                          1,
                        ),
                      ),
                      Expanded(
                        child: _buildNavItem(
                          Icons.access_time_filled_rounded,
                          "Kinerja",
                          2,
                        ),
                      ),
                      Expanded(
                        child: _buildNavItem(Icons.person_rounded, "Profil", 3),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index) {
    bool isSelected = _currentIndex == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_currentIndex == index) return;
        setState(() => _currentIndex = index);
        // Refresh user data (especially profile photo) when switching tabs
        _loadUserData();
      },
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.08 : 1.0,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              child: Icon(
                icon,
                color:
                    isSelected
                        ? const Color(0xFF2B83F6)
                        : const Color(0xFF1E293B).withValues(alpha: 0.72),
                size: 23,
              ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeInOut,
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color:
                    isSelected
                        ? const Color(0xFF2B83F6)
                        : const Color(0xFF1E293B).withValues(alpha: 0.75),
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================
// NOTIFICATION NAVIGATION & SHEET HELPER
// ==========================================================

void handleNotificationNavigation(
  BuildContext context,
  Map<String, dynamic> n, {
  ValueChanged<int>? onSwitchTab,
}) {
  // Dismiss this notification from server & badge
  final notifKey = n['id']?.toString() ?? '';
  if (notifKey.isNotEmpty) {
    NotificationService().dismissNotification(notifKey);
  }

  final String type = (n['type'] ?? '').toString().trim().toLowerCase();
  final String screen = (n['screen'] ?? '').toString().trim().toLowerCase();
  final String title = (n['title'] ?? '').toString().toLowerCase();
  final String body = (n['body'] ?? '').toString().toLowerCase();

  // 1. Tanggapan Usulan / Lapor Kendala
  if (screen == 'feedback_detail' ||
      screen == 'feedback' ||
      type == 'feedback') {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => const SuggestionFeedbackScreen(initialTabIndex: 1),
      ),
    );
    return;
  }

  // 2. Penugasan / Assignment
  if (screen == 'assignment' ||
      screen == 'assignment_list' ||
      type == 'assignment') {
    final rawTaskId = n['task_id']?.toString() ?? n['reference_id']?.toString();
    final parsedTaskId = rawTaskId != null ? int.tryParse(rawTaskId) : null;
    if (screen != 'assignment_list' &&
        parsedTaskId != null &&
        parsedTaskId > 0) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TaskDetailScreen(taskId: parsedTaskId),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AssignmentScreen()),
      );
    }
    return;
  }

  // 3. Izin Santri
  if (screen == 'izin_santri') {
    final String? id = n['id']?.toString() ?? n['permit_id']?.toString();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => IzinSantriScreen(initialPermitId: id),
      ),
    );
    return;
  }

  // 4. Approval Izin Pegawai (Atasan)
  if (screen == 'approval' ||
      screen == 'permit_approval' ||
      type == 'incoming') {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const MainPermitScreen(initialIndex: 1),
      ),
    );
    return;
  }

  // 5. Status Izin Pegawai (Pemohon)
  if (screen == 'permit' ||
      screen == 'history' ||
      type == 'update' ||
      title.contains('status izin')) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const MainPermitScreen()),
    );
    return;
  }

  // 6. Rapat / Undangan Rapat
  if (screen == 'meeting' ||
      type == 'meeting' ||
      type == 'meeting_invitation') {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const MeetingListScreen()),
    );
    return;
  }

  // 7. Jadwal Mengajar & Jurnal
  if (screen == 'teaching_schedule' || type == 'teaching_reminder') {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const TeachingScheduleScreen()),
    );
    return;
  }

  // 8. Presensi & Setoran Tahfidz
  if (screen == 'tahfidz') {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AbsensiTahfidzScreen()),
    );
    return;
  }

  // 9. Tukar Shift
  if (screen == 'shift_exchange') {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ShiftSwapScreen()),
    );
    return;
  }

  // 10. Tab Berita / Pengumuman
  if (screen == 'news' || screen == 'announcement') {
    if (onSwitchTab != null) {
      onSwitchTab(1);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const NewsScreen()),
      );
    }
    return;
  }

  // 11. Layar Presensi Pegawai (kartu presensi ada di Beranda tab 0)
  if (screen == 'attendance') {
    if (onSwitchTab != null) {
      onSwitchTab(0);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const SelfAttendanceRecapScreen(),
        ),
      );
    }
    return;
  }

  // 12. Beranda (Umum) / Broadcast tanpa layar khusus
  if (screen == 'general' ||
      type == 'broadcast' ||
      type == 'announcement' ||
      type == 'general') {
    if (onSwitchTab != null) {
      onSwitchTab(0);
    }
    return;
  }

  // Fallback terakhir bila judul/isi jelas menyinggung izin
  if (body.contains('izin')) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const MainPermitScreen()),
    );
  }
}

void showAppNotificationSheet(
  BuildContext context, {
  ValueChanged<int>? onSwitchTab,
}) {
  final future = NotificationService().getNotifications();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return FutureBuilder<List<dynamic>>(
        future: future,
        builder: (sheetContext, snapshot) {
          final isLoading = snapshot.connectionState == ConnectionState.waiting;
          final notifs = snapshot.data ?? [];
          final isEmpty = !isLoading && notifs.isEmpty;

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFFF3F4F6),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Notifikasi",
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1F2937),
                        ),
                      ),
                      if (!isLoading && notifs.isNotEmpty)
                        TextButton(
                          onPressed: () async {
                            await NotificationService().clearNotifications();
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                            }
                          },
                          child: Text(
                            "Hapus Semua",
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2563EB),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.notifications_none_rounded,
                          size: 48,
                          color: Colors.grey[300],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          "Tidak ada notifikasi",
                          style: GoogleFonts.poppins(
                            color: Colors.grey[500],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                      itemCount: notifs.length,
                      itemBuilder: (sheetContext, index) {
                        final n = notifs[index];
                        final String title = n['title'] ?? 'Title';
                        final String body = n['body'] ?? 'Body';
                        final String date = n['created_at'] ?? '';
                        final String status = n['status'] ?? '';
                        final String type = n['type'] ?? '';

                        Color iconBg = Colors.grey[200]!;
                        Color iconColor = Colors.grey;
                        IconData icon = Icons.notifications;

                        if (type == 'incoming' || status == 'Pending') {
                          iconBg = const Color(0xFFFEF3C7);
                          iconColor = const Color(0xFFD97706);
                          icon = Icons.access_time_filled;
                        } else if (status == 'Approved') {
                          iconBg = const Color(0xFFDCFCE7);
                          iconColor = const Color(0xFF166534);
                          icon = Icons.check_circle;
                        } else if (status == 'Rejected') {
                          iconBg = const Color(0xFFFEE2E2);
                          iconColor = const Color(0xFFDC2626);
                          icon = Icons.cancel;
                        } else if (type == 'assignment') {
                          iconBg = const Color(0xFFDBEAFE);
                          iconColor = const Color(0xFF2563EB);
                          icon = Icons.assignment_rounded;
                        } else if (type == 'meeting' ||
                            type == 'meeting_invitation') {
                          iconBg = const Color(0xFFEDE9FE);
                          iconColor = const Color(0xFF7C3AED);
                          icon = Icons.groups_rounded;
                        } else if (type == 'teaching_reminder') {
                          iconBg = const Color(0xFFE0F2FE);
                          iconColor = const Color(0xFF0284C7);
                          icon = Icons.school_rounded;
                        } else if (type == 'feedback') {
                          iconBg = const Color(0xFFCCFBF1);
                          iconColor = const Color(0xFF0D9488);
                          icon = Icons.feedback_rounded;
                        } else if (type == 'broadcast' ||
                            type == 'announcement' ||
                            type == 'general') {
                          iconBg = const Color(0xFFFEF3C7);
                          iconColor = const Color(0xFFD97706);
                          icon = Icons.campaign_rounded;
                        }

                        String timeStr = date;
                        if (date.contains(' ')) {
                          timeStr = date.split(' ')[1];
                          if (timeStr.length > 5) {
                            timeStr = timeStr.substring(0, 5);
                          }
                        }

                        return GestureDetector(
                          onTap: () {
                            Navigator.pop(sheetContext); // Close bottom sheet
                            handleNotificationNavigation(
                              context,
                              Map<String, dynamic>.from(n),
                              onSwitchTab: onSwitchTab,
                            );
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.02),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: iconBg,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(icon, color: iconColor, size: 20),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              title,
                                              style: GoogleFonts.poppins(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                                color: const Color(0xFF1F2937),
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            timeStr,
                                            style: GoogleFonts.poppins(
                                              fontSize: 11,
                                              color: const Color(0xFF9CA3AF),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        body,
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: const Color(0xFF6B7280),
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      );
    },
  );
}

// ==========================================================
// WIDGET UI: HOME TAB
// ==========================================================

class HomeTab extends StatelessWidget {
  final String fullName;
  final String unitName;
  final String deptName;
  final String positionName;
  final String profilePhoto;
  final List<dynamic> recentActivities;
  final bool isLoading;
  final VoidCallback onAttendanceTap;
  final String attendanceStatus;
  final String timeIn;
  final String timeOut;
  final int positionLevel;

  final String todaySchedule;
  final bool isKoordinator;
  final bool isSwapped;
  final String? swapPartnerName;
  final bool canApprovePermits;
  final bool isWaliKelas;
  final String currentAddress;
  final Position? currentPosition;
  final Future<void> Function() onRefresh;
  final bool isSubmittingAttendance;

  const HomeTab({
    super.key,
    required this.fullName,
    required this.unitName,
    required this.deptName,
    required this.positionName,
    required this.recentActivities,
    required this.isLoading,
    required this.onAttendanceTap,
    required this.attendanceStatus,
    required this.timeIn,
    required this.timeOut,
    required this.todaySchedule,
    required this.isKoordinator,
    required this.profilePhoto,
    required this.newsList,
    required this.isLoadingNews,
    required this.isSwapped,
    this.swapPartnerName,
    required this.canApprovePermits,
    required this.isWaliKelas,
    required this.positionLevel,
    required this.currentAddress,
    this.currentPosition,
    required this.onRefresh,
    required this.onSeeAllNews,
    this.isSubmittingAttendance = false,
  });

  final List<News> newsList;
  final bool isLoadingNews;
  final VoidCallback onSeeAllNews;
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // Banner sticky di atas profil
          const OfflineSyncBanner(margin: EdgeInsets.fromLTRB(16, 6, 16, 4)),
          Expanded(
            child: RefreshIndicator(
              onRefresh: onRefresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(context),
                    const SizedBox(height: 20),
                    _buildStatusCard(),
                    const SizedBox(height: 16),
                    _buildLocationCard(),
                    const SizedBox(height: 27),
                    _buildSectionTitle('Aktivitas Terbaru'),
                    const SizedBox(height: 20),
                    _buildRecentActivityList(),
                    const SizedBox(height: 27),
                    _buildSectionTitle('Menu Islami'),
                    const SizedBox(height: 12),
                    _buildServicesGrid(context),
                    const SizedBox(height: 24),
                    _buildNewsBanner(context),
                    const SizedBox(height: 24),
                    _buildSectionTitle('Menu Umum'),
                    const SizedBox(height: 12),
                    _buildGeneralMenuGrid(context),
                    // Show Education Menu Only If User Has Permission
                    if (AccessControl.can('can_access_education')) ...[
                      const SizedBox(height: 24),
                      _buildSectionTitle('Menu Pendidikan'),
                      const SizedBox(height: 12),
                      _buildEducationMenuGrid(context),
                    ],
                    // Show Tahfidz Menu If User Has Tahfidz or Tahfidz Monitoring Permission
                    if (AccessControl.can('can_access_tahfidz') ||
                        AccessControl.can('can_access_tahfidz_monitoring') ||
                        AccessControl.can('access_tahfidz_monitoring')) ...[
                      const SizedBox(height: 24),
                      _buildSectionTitle('Menu Tahfidz'),
                      const SizedBox(height: 12),
                      _buildTahfidzMenuGrid(context),
                    ],
                    // Show Kepala Bidang / Jabatan Menu Only If User Has Permission
                    if (AccessControl.can('can_access_kabid')) ...[
                      const SizedBox(height: 24),
                      _buildSectionTitle(_getKabidMenuTitle()),
                      const SizedBox(height: 12),
                      _buildKabidMenuGrid(context),
                    ],
                    // Show Kesantrian Menu Only If User Has Permission
                    if (AccessControl.can('can_access_kesantrian')) ...[
                      const SizedBox(height: 24),
                      _buildSectionTitle('Menu Kesantrian'),
                      const SizedBox(height: 12),
                      _buildKesantrianMenuGrid(context),
                    ],
                    // Show Homeroom Menu Only If User is Wali Kelas
                    if (isWaliKelas || AccessControl.can('is_wali_kelas')) ...[
                      const SizedBox(height: 24),
                      _buildSectionTitle('Menu Wali Kelas'),
                      const SizedBox(height: 12),
                      _buildHomeroomMenuGrid(context),
                    ],
                    const SizedBox(height: 110),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: Colors.blueAccent,
          child: ClipOval(
            child: () {
              final String? photoUrl = ApiConstants.getProfilePhotoUrl(
                profilePhoto,
              );
              return (photoUrl != null && photoUrl.isNotEmpty)
                  ? CachedNetworkImage(
                    key: ValueKey(photoUrl),
                    imageUrl: photoUrl,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    placeholder:
                        (context, url) => const SizedBox(
                          width: 48,
                          height: 48,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    errorWidget:
                        (context, url, error) =>
                            const Icon(Icons.person, color: Colors.white),
                  )
                  : const Icon(Icons.person, color: Colors.white);
            }(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ahlan,',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              Text(
                fullName,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              // Show subtitle: unitName for staff, positionName for managers
              if (unitName.trim().isNotEmpty ||
                  positionName.trim().isNotEmpty ||
                  deptName.trim().isNotEmpty)
                Text(
                  [
                    unitName.trim().isNotEmpty
                        ? unitName.trim()
                        : positionName.trim(),
                    deptName.trim(),
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: Colors.grey[500],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
        StreamBuilder<int>(
          stream: NotificationService().unreadCountStream,
          initialData: 0,
          builder: (context, snapshot) {
            final count = snapshot.data ?? 0;
            return Stack(
              alignment: Alignment.topRight,
              children: [
                IconButton(
                  onPressed: () => showAppNotificationSheet(context),
                  icon: const Icon(
                    Icons.notifications_none,
                    color: Colors.black87,
                  ),
                ),
                if (count > 0)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Text(
                        count > 99 ? '99+' : count.toString(),
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildLocationCard() {
    final bool hasGps = currentPosition != null;
    final Color gpsColor = hasGps ? Colors.green : const Color(0xFFD97706);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F3C88).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.location_on_rounded,
                  color: Color(0xFF1F3C88),
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Lokasi Anda Saat Ini",
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      currentAddress,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Map Section (Google Maps style view with POIs, Zoom controls, Recenter, and Google Logo)
          _GoogleMapLocationCard(currentPosition: currentPosition),
          const SizedBox(height: 18),
          // Footer
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: gpsColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hasGps
                      ? Icons.gps_fixed_rounded
                      : Icons.gps_not_fixed_rounded,
                  color: gpsColor,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasGps ? "GPS Akurat" : "Mencari sinyal GPS...",
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color:
                            hasGps
                                ? Colors.green.shade700
                                : const Color(0xFFB45309),
                      ),
                    ),
                    Text(
                      hasGps
                          ? "Lokasi diperbarui saat ini"
                          : "Pastikan layanan lokasi aktif",
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard() {
    final now = DateTime.now();
    final dateStr = DateFormat('EEEE, dd MMMM yyyy', 'id_ID').format(now);

    String statusLabel = "Belum Absen";
    Color statusColor = Colors.grey;
    String displayTime = "--:--";
    String btnText = "Absen Masuk";
    Color btnColor = const Color(0xFF1F3C88);
    IconData btnIcon = Icons.login;

    if (attendanceStatus == "SUDAH_MASUK") {
      statusLabel = "Sudah Masuk";
      statusColor = Colors.green;
      displayTime = _formatTime(timeIn);
      btnText = "Absen Pulang";
      btnColor = Colors.orange;
      btnIcon = Icons.logout;
    } else if (attendanceStatus == "SELESAI") {
      statusLabel = "Selesai";
      statusColor = const Color(0xFF1F3C88);
      displayTime = _formatTime(timeOut);
      btnText = "Absensi Selesai";
      btnColor = Colors.grey;
      btnIcon = Icons.check_circle;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Status Absensi',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            statusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      dateStr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: Colors.grey[600],
                      ),
                    ),
                    Text(
                      displayTime,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1F3C88),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // --- SCHEDULE SECTION ---
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F9FA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.grey.withValues(alpha: 0.1),
              ), // Perbaikan: withOpacity
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.calendar_today_outlined,
                    color: Color(0xFF546E7A),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            "Jam Kerja Hari Ini",
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                          if (isSwapped) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF2FF),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                "Tukar Shift",
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1F3C88),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        todaySchedule,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF263238),
                        ),
                      ),
                      if (isSwapped && swapPartnerName != null)
                        Text(
                          "Partner: $swapPartnerName",
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontStyle: FontStyle.italic,
                            color: Colors.grey[600],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed:
                  (attendanceStatus == "SELESAI" || isSubmittingAttendance)
                      ? null
                      : onAttendanceTap,
              icon:
                  isSubmittingAttendance
                      ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                      : Icon(btnIcon),
              label: Text(isSubmittingAttendance ? "Memproses..." : btnText),
              style: ElevatedButton.styleFrom(
                backgroundColor: btnColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(String time) {
    if (time == "-" || time.isEmpty) return "--:--";
    try {
      // Handle HH:mm:ss result from DB
      final parts = time.split(':');
      if (parts.length >= 2) {
        return "${parts[0]}:${parts[1]}";
      }
      return time;
    } catch (e) {
      return time;
    }
  }

  String _formatDateIndo(String dateStr) {
    if (dateStr == "-" || dateStr.isEmpty) return "-";
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('dd MMM yyyy', 'id_ID').format(date);
    } catch (e) {
      return dateStr;
    }
  }

  Widget _buildRecentActivityList() {
    if (isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (recentActivities.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Center(
          child: Text(
            "Belum ada aktivitas",
            style: GoogleFonts.poppins(color: Colors.grey),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: List.generate(recentActivities.length, (index) {
          final activity = recentActivities[index];
          final bool isLast = index == recentActivities.length - 1;
          String type = activity['type'] ?? "Aktivitas";
          String time = _formatTime(activity['time'] ?? "-");
          String date = _formatDateIndo(activity['date'] ?? "-");
          String status = activity['status'] ?? "Hadir";
          bool isMasuk = type.toLowerCase().contains("masuk");

          return Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 14.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color:
                        isMasuk ? const Color(0xFFEEF2FF) : Colors.orange[50],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isMasuk ? Icons.login : Icons.logout,
                    color: isMasuk ? const Color(0xFF1F3C88) : Colors.orange,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        type,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        date,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      time,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        status,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildNewsBanner(BuildContext context) {
    if (isLoadingNews) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Berita Terbaru', action: 'Lihat Semua'),
        const SizedBox(height: 12),
        if (newsList.isEmpty)
          Container(
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Text(
                "Tidak ada berita saat ini",
                style: GoogleFonts.poppins(color: Colors.grey),
              ),
            ),
          )
        else
          SizedBox(
            height: 180,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: newsList.length,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              itemBuilder: (context, index) {
                final news = newsList[index];
                return _buildNewsCard(context, news);
              },
            ),
          ),
      ],
    );
  }

  Widget _buildNewsCard(BuildContext context, News news) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => NewsDetailScreen(news: news)),
        );
      },
      child: Container(
        width: 280,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (news.coverPhoto.trim().isNotEmpty)
                CachedNetworkImage(
                  imageUrl: news.coverPhoto,
                  fit: BoxFit.cover,
                  placeholder:
                      (_, __) => Container(color: const Color(0xFFE2E8F0)),
                  errorWidget:
                      (_, __, ___) => Container(
                        color: const Color(0xFFEEF2FF),
                        child: const Icon(
                          Icons.article_outlined,
                          color: Color(0xFF1F3C88),
                          size: 36,
                        ),
                      ),
                )
              else
                Container(
                  color: const Color(0xFFEEF2FF),
                  child: const Icon(
                    Icons.article_outlined,
                    color: Color(0xFF1F3C88),
                    size: 36,
                  ),
                ),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.8),
                    ],
                  ),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        news.category,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      news.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServicesGrid(BuildContext context) {
    final services = [
      {'title': 'Al Quran', 'icon': Icons.menu_book, 'color': Colors.orange},
      {
        'title': 'Dzikir & Do\'a',
        'icon': Icons.nights_stay,
        'color': Colors.green,
      },
      {'title': 'Arah Kiblat', 'icon': Icons.explore, 'color': Colors.red},
      {'title': 'TV Sunnah', 'icon': Icons.live_tv, 'color': Colors.purple},
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children:
          services.map((service) {
            return Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 96),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      if (service['title'] == 'Arah Kiblat') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const QiblaScreen(),
                          ),
                        );
                      } else if (service['title'] == 'Al Quran') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const QuranListScreen(),
                          ),
                        );
                      } else if (service['title'] == 'Dzikir & Do\'a') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const DzikirDoaScreen(),
                          ),
                        );
                      } else if (service['title'] == 'TV Sunnah') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AssunnahTvScreen(),
                          ),
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 8,
                      ),
                      child: Column(
                        mainAxisAlignment:
                            MainAxisAlignment.center, // Center vertically
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: (service['color'] as Color).withValues(
                                alpha: 0.1,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              service['icon'] as IconData,
                              color: service['color'] as Color,
                              size: 20,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            service['title'] as String,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
    );
  }

  Widget _buildGeneralMenuGrid(BuildContext context) {
    final menus = [
      {'title': 'Izin Kerja', 'icon': Icons.work_outline, 'color': Colors.blue},
      {'title': 'Rapat Pertemuan', 'icon': Icons.groups, 'color': Colors.amber},
      {
        'title': 'Inventaris Barang',
        'icon': Icons.inventory_2,
        'color': Colors.teal,
      },
      {'title': 'Penggajian', 'icon': Icons.payments, 'color': Colors.pink},
      {
        'title': 'Tukar Shift',
        'icon': Icons.swap_horiz,
        'color': Colors.indigo,
      },
      {'title': 'Penugasan', 'icon': Icons.assignment, 'color': Colors.orange},
      {
        'title': 'Rekap Kehadiran',
        'icon': Icons.history_rounded,
        'color': Colors.green,
      },
      {
        'title': 'Laporan Kerja',
        'icon': Icons.assignment_turned_in,
        'color': Colors.deepOrange,
      },
      {
        'title': 'Lapor Pelanggaran',
        'icon': Icons.gavel_rounded,
        'color': Colors.redAccent,
      },
    ];

    return Column(
      children: [
        Row(
          children:
              menus
                  .sublist(0, 3)
                  .map((menu) => Expanded(child: _buildMenuCard(context, menu)))
                  .toList(),
        ),
        const SizedBox(height: 8),
        Row(
          children:
              menus
                  .sublist(3, 6)
                  .map((menu) => Expanded(child: _buildMenuCard(context, menu)))
                  .toList(),
        ),
        const SizedBox(height: 8),
        Row(
          children:
              menus
                  .sublist(6, 9)
                  .map((menu) => Expanded(child: _buildMenuCard(context, menu)))
                  .toList(),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title, {String? action}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        if (action != null)
          TextButton(
            onPressed: action == 'Lihat Semua' ? onSeeAllNews : () {},
            child: Text(
              action,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: const Color(0xFF1F3C88),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEducationMenuGrid(BuildContext context) {
    final row1 = [
      {
        'title': 'Data Siswa',
        'icon': Icons.people_outline_rounded,
        'color': const Color(0xFF1F3C88),
      },
      {
        'title': 'Data Guru',
        'icon': Icons.person_outline_rounded,
        'color': const Color(0xFF059669),
      },
      {
        'title': 'Data Kelas',
        'icon': Icons.meeting_room_outlined,
        'color': const Color(0xFFD97706),
      },
    ];
    final row2 = [
      {
        'title': 'Mata Pelajaran',
        'icon': Icons.book_outlined,
        'color': const Color(0xFF2563EB),
      },
      {
        'title': 'RPP',
        'icon': Icons.assignment_outlined,
        'color': const Color(0xFF1F3C88),
      },
      {
        'title': 'Rekap Presensi',
        'icon': Icons.assignment_ind_outlined,
        'color': const Color(0xFFDC2626),
      },
    ];
    final row3 = [
      {
        'title': 'Kalender Akademik',
        'icon': Icons.event_note_outlined,
        'color': const Color(0xFF0284C7),
      },
      {
        'title': 'Absensi Makan',
        'icon': Icons.restaurant_rounded,
        'color': const Color(0xFFEA580C),
      },
      {
        'title': 'Aktivitas Siswa',
        'icon': Icons.local_activity_outlined,
        'color': const Color(0xFF059669),
      },
    ];

    Widget buildQuickAction({
      required String title,
      required IconData icon,
      required Color color,
      required Color bgColor,
    }) {
      return Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: () => _handleMenuNavigation(context, title),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            constraints: const BoxConstraints(minHeight: 74),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.045),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF0F172A),
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        // 1. Primary Hero Card — Jadwal Mengajar
        Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: () => _handleMenuNavigation(context, 'Jadwal Mengajar'),
            borderRadius: BorderRadius.circular(20),
            child: Ink(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  colors: [Color(0xFF1F3C88), Color(0xFF2B52B8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1F3C88).withValues(alpha: 0.22),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.calendar_today_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Jadwal Mengajar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Two Side-by-Side Soft Feature Cards
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: buildQuickAction(
                  title: 'Input Penilaian Siswa',
                  icon: Icons.edit_note_rounded,
                  color: const Color(0xFF2563EB),
                  bgColor: const Color(0xFFEFF6FF),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: buildQuickAction(
                  title: 'Koreksi LJK',
                  icon: Icons.document_scanner_rounded,
                  color: const Color(0xFF0284C7),
                  bgColor: const Color(0xFFE0F2FE),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. Clean 3x3 Administrative & Academic Grid
        Row(
          children:
              row1
                  .map((menu) => Expanded(child: _buildMenuCard(context, menu)))
                  .toList(),
        ),
        const SizedBox(height: 8),
        Row(
          children:
              row2
                  .map((menu) => Expanded(child: _buildMenuCard(context, menu)))
                  .toList(),
        ),
        const SizedBox(height: 8),
        Row(
          children:
              row3
                  .map((menu) => Expanded(child: _buildMenuCard(context, menu)))
                  .toList(),
        ),
      ],
    );
  }

  Widget _buildTahfidzMenuGrid(BuildContext context) {
    final bool canAccessMonitoring =
        AccessControl.can('can_access_tahfidz_monitoring') ||
        AccessControl.can('access_tahfidz_monitoring');
    final bool canAccessTahfidzOps =
        AccessControl.can('can_access_tahfidz') ||
        AccessControl.can('access_tahfidz');
    final bool isUserKoordinator =
        isKoordinator || AccessControl.can('is_koordinator');

    final mainMenus = [
      {
        'title': 'Absensi Tahfidz',
        'icon': Icons.how_to_reg,
        'color': Colors.indigo,
      },
      {
        'title': 'Baseline Hafalan',
        'icon': Icons.flag,
        'color': Colors.orangeAccent,
      },
      {
        'title': 'Penilaian',
        'icon': Icons.grade_rounded,
        'color': Colors.amber,
      },
      {'title': 'Profil Santri', 'icon': Icons.person, 'color': Colors.purple},
    ];

    return Column(
      children: [
        if (canAccessMonitoring) ...[
          _buildFullWidthMenuCard(context, {
            'title': 'Dashboard Tahfidz',
            'subtitle': 'Monitoring Hafalan Santri',
            'icon': Icons.dashboard_customize_outlined,
            'color': Colors.teal,
            'gradientColors': [Colors.teal.shade700, Colors.cyan.shade600],
            'textColor': Colors.white,
            'iconColor': Colors.white,
            'iconBgColor': Colors.white.withValues(alpha: 0.2),
          }),
          if (canAccessTahfidzOps) const SizedBox(height: 12),
        ],
        if (canAccessTahfidzOps) ...[
          Row(
            children:
                mainMenus
                    .map(
                      (menu) => Expanded(child: _buildMenuCard(context, menu)),
                    )
                    .toList(),
          ),
          const SizedBox(height: 12),
          _buildFullWidthMenuCard(context, {
            'title': 'Setoran',
            'subtitle': 'Input hafalan baru santri',
            'icon': Icons.edit_note_rounded,
            'color': Colors.teal,
          }),
        ],
        if (isUserKoordinator) ...[
          const SizedBox(height: 12),
          _buildFullWidthMenuCard(context, {
            'title': 'Absensi Pengampu',
            'subtitle': 'Absensi kehadiran guru/pengampu',
            'icon': Icons.co_present,
            'color': Colors.deepPurple,
          }),
        ],
      ],
    );
  }

  Widget _buildKesantrianMenuGrid(BuildContext context) {
    final remainingMenus = [
      {
        'title': 'Absensi Makan',
        'icon': Icons.restaurant_rounded,
        'color': Colors.orange,
      },
      {'title': 'Kepulangan', 'icon': Icons.home_rounded, 'color': Colors.teal},
      {
        'title': 'Izin Santri',
        'icon': Icons.fact_check_rounded,
        'color': Colors.green,
      },
      {
        'title': 'Aktivitas Siswa',
        'icon': Icons.local_activity_outlined,
        'color': Colors.teal,
      },
    ];

    return Column(
      children: [
        _buildFullWidthMenuCard(context, {
          'title': 'Absensi Asrama',
          'subtitle': 'Kehadiran santri di asrama harian',
          'icon': Icons.night_shelter_rounded,
          'color': Colors.blueGrey,
        }),
        const SizedBox(height: 12),
        Row(
          children:
              remainingMenus
                  .map((menu) => Expanded(child: _buildMenuCard(context, menu)))
                  .toList(),
        ),
      ],
    );
  }

  String _getKabidMenuTitle() {
    String title = positionName.trim();
    if (title.isEmpty) {
      if (positionLevel == 1) {
        title = 'Mudir';
      } else if (positionLevel == 2) {
        title = 'Kepala Bidang';
      } else if (positionLevel == 3) {
        title = 'Kepala Unit';
      } else if (positionLevel == 4) {
        title = 'Guru';
      } else if (positionLevel == 5) {
        title = 'Staf';
      } else {
        title = 'Kepala Bidang';
      }
    }

    if (title.toLowerCase().startsWith('menu ')) {
      return title;
    }
    return 'Menu $title';
  }

  Widget _buildKabidMenuGrid(BuildContext context) {
    final menus = [
      {
        'title': 'Data Presensi',
        'icon': Icons.calendar_today_rounded,
        'color': Colors.blue,
      },
      {
        'title': 'Rekap Absensi',
        'icon': Icons.analytics_rounded,
        'color': Colors.orange,
      },
      {
        'title': 'Absensi Manual',
        'icon': Icons.edit_calendar_rounded,
        'color': Colors.teal,
      },
      {
        'title': 'Approve Kas',
        'icon': Icons.payments_outlined,
        'color': Colors.indigo,
      },
    ];

    return Row(
      children:
          menus
              .map((menu) => Expanded(child: _buildMenuCard(context, menu)))
              .toList(),
    );
  }

  Widget _buildHomeroomMenuGrid(BuildContext context) {
    final menus = [
      {
        'title': 'Absensi Siswa',
        'icon': Icons.how_to_reg_rounded,
        'color': Colors.blueAccent,
      },
      {
        'title': 'Absensi Per Mapel',
        'icon': Icons.view_agenda_outlined,
        'color': Colors.indigoAccent,
      },
      {
        'title': 'Rekap Jurnal',
        'icon': Icons.menu_book_rounded,
        'color': Colors.green,
      },
      {
        'title': 'Rekap Penilaian',
        'icon': Icons.assignment_turned_in_rounded,
        'color': Colors.orangeAccent,
      },
    ];

    return Row(
      children:
          menus
              .map((menu) => Expanded(child: _buildMenuCard(context, menu)))
              .toList(),
    );
  }

  Widget _buildMenuCard(BuildContext context, Map<String, dynamic> menu) {
    return Container(
      constraints: const BoxConstraints(minHeight: 104),
      margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _handleMenuNavigation(context, menu['title'] as String),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: (menu['color'] as Color).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    menu['icon'] as IconData,
                    color: menu['color'] as Color,
                    size: 20,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  menu['title'] as String,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    height: 1.25,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFullWidthMenuCard(
    BuildContext context,
    Map<String, dynamic> menu,
  ) {
    final Color baseColor = menu['color'] as Color;
    final List<Color> gradientColors =
        menu['gradientColors'] as List<Color>? ??
        [baseColor.withValues(alpha: 0.1), Colors.white];
    final Color textColor =
        menu['textColor'] as Color? ?? const Color(0xFF1E293B);
    final Color subtitleColor =
        menu['textColor'] as Color? ?? const Color(0xFF64748B);
    final Color iconBgColor =
        menu['iconBgColor'] as Color? ?? baseColor.withValues(alpha: 0.2);
    final Color iconColor = menu['iconColor'] as Color? ?? baseColor;

    return Container(
      width: double.infinity,
      height: 80,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        boxShadow: [
          BoxShadow(
            color:
                (menu['gradientColors'] != null)
                    ? (menu['gradientColors'] as List<Color>)[0].withValues(
                      alpha: 0.2,
                    )
                    : Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _handleMenuNavigation(context, menu['title'] as String),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    menu['icon'] as IconData,
                    color: iconColor,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        menu['title'] as String,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      if (menu['subtitle'] != null)
                        Text(
                          menu['subtitle'] as String,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: subtitleColor.withValues(alpha: 0.8),
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color:
                      (menu['textColor'] != null)
                          ? (menu['textColor'] as Color).withValues(alpha: 0.5)
                          : (menu['color'] as Color).withValues(alpha: 0.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _proceedToSetoran(BuildContext context, TahfidzProvider provider) {
    if (!isKoordinator &&
        (!provider.isHalaqohOpened || !provider.isAttendanceSubmitted)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !provider.isHalaqohOpened
                ? 'Mohon buka halaqoh dulu'
                : 'Mohon absen santri dulu',
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CatatanSetoranScreen()),
    );
  }

  void _handleMenuNavigation(BuildContext context, String title) {
    String navTitle = title.trim();
    if (navTitle == 'Dashboard Tahfidz') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const TahfidzDashboardScreen()),
      );
    } else if (navTitle == 'Aktivitas Siswa') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const StudentActivityListScreen(),
        ),
      );
    } else if (navTitle == 'Absensi Tahfidz') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AbsensiTahfidzScreen()),
      );
    } else if (navTitle == 'Absensi Pengampu') {
      if (isKoordinator) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const AbsensiPengampuScreen(),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Akses ditolak. Menu ini hanya untuk koordinator."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } else if (navTitle == 'Setoran') {
      final provider = Provider.of<TahfidzProvider>(context, listen: false);

      // Jika data belum di-load (misal baru login), load dulu sebentar
      if (provider.teacherId == null) {
        SharedPreferences.getInstance().then((prefs) {
          int? tid = prefs.getInt('userId');
          String? tname = prefs.getString('fullName');
          provider.fetchMyStudents(tid, teacherName: tname).then((_) {
            if (context.mounted) {
              _proceedToSetoran(context, provider);
            }
          });
        });
        return;
      }

      _proceedToSetoran(context, provider);
    } else if (navTitle == 'Baseline Hafalan') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const BaselineTahfidzScreen()),
      );
    } else if (navTitle == 'Penilaian') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const PenilaianTahfidzScreen()),
      );
    } else if (navTitle == 'Profil Santri') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const ProfilSantriScreen()),
      );
    } else if (navTitle == 'RPP') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const RppScreen()),
      );
    } else if (navTitle == 'Jadwal Mengajar') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const TeachingScheduleScreen()),
      );
    } else if (navTitle == 'Input Penilaian Siswa') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const StudentGradingScreen()),
      );
    } else if (navTitle == 'Koreksi LJK' || navTitle == 'Koreksi LJK (OMR)') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const ExamPackageListScreen()),
      );
    } else if (navTitle == 'Rekap Presensi') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AttendanceRecapScreen()),
      );
    } else if (navTitle == 'Data Kelas') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const ClassListScreen()),
      );
    } else if (navTitle == 'Mata Pelajaran') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const SubjectListScreen()),
      );
    } else if (navTitle == 'Data Siswa') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const StudentDataScreen()),
      );
    } else if (navTitle == 'Kalender Akademik') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AcademicCalendarScreen()),
      );
    } else if (navTitle == 'Data Guru') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const TeacherDataScreen()),
      );
    } else if (navTitle == 'Izin Kerja') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const MainPermitScreen()),
      );
    } else if (navTitle == 'Rapat Pertemuan') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const MeetingListScreen()),
      );
    } else if (navTitle == 'Inventaris Barang') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const InventoryCategoryScreen(),
        ),
      );
    } else if (navTitle == 'Penggajian') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const PayrollHistoryScreen()),
      );
    } else if (navTitle == 'Tukar Shift') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const ShiftSwapScreen()),
      ).then((_) => onRefresh());
    } else if (navTitle == 'Penugasan') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AssignmentScreen()),
      );
    } else if (navTitle == 'Rekap Kehadiran') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const SelfAttendanceRecapScreen(),
        ),
      );
    } else if (navTitle == 'Laporan Kerja') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const WorkReportScreen()),
      );
    } else if (navTitle == 'Data Presensi') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const DataPresensiScreen()),
      );
    } else if (navTitle == 'Rekap Absensi') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const RekapAbsensiScreen()),
      );
    } else if (navTitle == 'Absensi Manual') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AbsensiManualScreen()),
      );
    } else if (navTitle == 'Approve Kas') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Menu Approve Kas masih dalam pengembangan"),
          backgroundColor: Colors.blue,
        ),
      );
    } else if (navTitle == 'Absensi Asrama') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AbsensiAsramaScreen()),
      );
    } else if (navTitle == 'Absensi Makan') {
      final bool isMusyrif = positionName.toLowerCase().contains('musyrif');
      final bool isKesantrian =
          isMusyrif ||
          deptName.toLowerCase().contains('kesantrian') ||
          positionName.toLowerCase().contains('kesantrian');
      final bool isOperator = isKesantrian || isWaliKelas;
      final WidgetBuilder operatorPage =
          isKesantrian
              ? (_) => const AbsensiMakanScreen()
              : (_) => const AbsensiMakanPendidikanScreen();

      if (AccessControl.can('can_access_meal_monitoring')) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (_) => MealMonitoringPimpinanScreen(
                  operatorBuilder: isOperator ? operatorPage : null,
                ),
          ),
        );
      } else {
        Navigator.push(context, MaterialPageRoute(builder: operatorPage));
      }
    } else if (navTitle == 'Lapor Pelanggaran') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const PelanggaranScreen()),
      );
    } else if (navTitle == 'Kepulangan') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const KepulanganScreen()),
      );
    } else if (navTitle == 'Absensi Siswa' ||
        navTitle == 'Absensi Siswa di Kelas') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const StudentAttendanceScreen(),
        ),
      );
    } else if (navTitle == 'Absensi Per Mapel') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const SubjectAttendanceScreen(),
        ),
      );
    } else if (navTitle == 'Rekap Jurnal') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const JournalRecapScreen()),
      );
    } else if (navTitle == 'Rekap Penilaian') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const GradeRecapScreen()),
      );
    } else if (navTitle == 'Izin Santri') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const IzinSantriScreen()),
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Menu $title akan segera hadir')));
    }
  }
}

class _LocationPulse extends StatefulWidget {
  const _LocationPulse();

  @override
  State<_LocationPulse> createState() => _LocationPulseState();
}

class _LocationPulseState extends State<_LocationPulse>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 60 * _controller.value,
              height: 60 * _controller.value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.blue.withValues(
                  alpha: 0.2 * (1 - _controller.value),
                ),
              ),
            ),
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.blue,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withValues(alpha: 0.3),
                    blurRadius: 6,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = Colors.grey.withValues(alpha: 0.2)
          ..strokeWidth = 1.5;

    canvas.drawLine(const Offset(0, 40), Offset(size.width, 100), paint);
    canvas.drawLine(
      Offset(size.width * 0.3, 0),
      Offset(size.width * 0.4, size.height),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.7, 0),
      Offset(size.width * 0.6, size.height),
      paint,
    );
    canvas.drawLine(const Offset(0, 120), Offset(size.width, 140), paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

class _GoogleMapLocationCard extends StatefulWidget {
  final Position? currentPosition;

  const _GoogleMapLocationCard({this.currentPosition});

  @override
  State<_GoogleMapLocationCard> createState() => _GoogleMapLocationCardState();
}

class _GoogleMapLocationCardState extends State<_GoogleMapLocationCard> {
  int _zoom = 16;

  void _zoomIn() {
    if (_zoom < 19) {
      setState(() {
        _zoom++;
      });
    }
  }

  void _zoomOut() {
    if (_zoom > 12) {
      setState(() {
        _zoom--;
      });
    }
  }

  void _recenter() {
    setState(() {
      _zoom = 16;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pos = widget.currentPosition;

    return Container(
      height: 165,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
        color: const Color(0xFFF1F5F9),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Map Tiles Layer (Google Maps Roadmap Tiles)
            if (pos != null)
              LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final h = constraints.maxHeight;

                  final lat = pos.latitude;
                  final lon = pos.longitude;

                  final n = 1 << _zoom; // 2^_zoom
                  final latRad = lat * math.pi / 180.0;
                  final exactX = (lon + 180.0) / 360.0 * n;
                  final exactY =
                      (1.0 -
                          (math.log(
                                math.tan(latRad) + (1.0 / math.cos(latRad)),
                              ) /
                              math.pi)) /
                      2.0 *
                      n;

                  final tileX = exactX.floor();
                  final tileY = exactY.floor();

                  final fracX = exactX - tileX;
                  final fracY = exactY - tileY;

                  final centerTileLeft = w / 2.0 - fracX * 256.0;
                  final centerTileTop = h / 2.0 - fracY * 256.0;

                  List<Widget> tileWidgets = [];

                  for (int dx = -2; dx <= 2; dx++) {
                    for (int dy = -2; dy <= 2; dy++) {
                      final curTileX = tileX + dx;
                      final curTileY = tileY + dy;
                      final left = centerTileLeft + dx * 256.0;
                      final top = centerTileTop + dy * 256.0;

                      final tileUrl =
                          "https://mt1.google.com/vt/lyrs=m&x=$curTileX&y=$curTileY&z=$_zoom";

                      tileWidgets.add(
                        Positioned(
                          left: left,
                          top: top,
                          width: 256.0,
                          height: 256.0,
                          child: CachedNetworkImage(
                            imageUrl: tileUrl,
                            fit: BoxFit.cover,
                            placeholder:
                                (context, url) =>
                                    Container(color: const Color(0xFFF1F5F9)),
                            errorWidget:
                                (context, url, error) =>
                                    CustomPaint(painter: _MapGridPainter()),
                          ),
                        ),
                      );
                    }
                  }

                  return Stack(children: tileWidgets);
                },
              )
            else
              Positioned.fill(child: CustomPaint(painter: _MapGridPainter())),

            // Center User Location Pulse
            const _LocationPulse(),

            // Top-Right Recenter Button
            Positioned(
              top: 10,
              right: 10,
              child: Material(
                color: Colors.white,
                shape: const CircleBorder(),
                elevation: 2,
                child: InkWell(
                  onTap: _recenter,
                  customBorder: const CircleBorder(),
                  child: const Padding(
                    padding: EdgeInsets.all(7.0),
                    child: Icon(
                      Icons.my_location_rounded,
                      size: 18,
                      color: Color(0xFF5F6368),
                    ),
                  ),
                ),
              ),
            ),

            // Bottom-Right Zoom Controls (+ / -)
            Positioned(
              bottom: 10,
              right: 10,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: _zoomIn,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(8),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.0,
                          vertical: 6.0,
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: Color(0xFF5F6368),
                        ),
                      ),
                    ),
                    Container(
                      width: 22,
                      height: 1,
                      color: const Color(0xFFE0E0E0),
                    ),
                    InkWell(
                      onTap: _zoomOut,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(8),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.0,
                          vertical: 6.0,
                        ),
                        child: Icon(
                          Icons.remove_rounded,
                          size: 18,
                          color: Color(0xFF5F6368),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
