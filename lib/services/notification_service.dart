import 'dart:async';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'perpulangan_service.dart';

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse notificationResponse) {
  if (notificationResponse.actionId != null) {
    NotificationService.handleActionResponse(
      notificationResponse.actionId!,
      notificationResponse.payload,
    );
  }
}

class NotificationService {
  // 1. Singleton Pattern
  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() {
    return _instance;
  }

  NotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Timer? _timer;
  final Set<String> _processedIds = {};
  DateTime? _lastFetchTime;
  static const Duration _pollingInterval = Duration(minutes: 5);

  final StreamController<String?> _selectNotificationController =
      StreamController<String?>.broadcast();
  Stream<String?> get selectNotificationStream =>
      _selectNotificationController.stream;

  final StreamController<int> _unreadCountController =
      StreamController<int>.broadcast();
  Stream<int> get unreadCountStream => _unreadCountController.stream;

  final StreamController<List<dynamic>> _notificationsStreamController =
      StreamController<List<dynamic>>.broadcast();
  Stream<List<dynamic>> get notificationsStream =>
      _notificationsStreamController.stream;

  // 2. Initialization
  Future<void> init() async {
    if (kIsWeb) return;
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@drawable/ic_stat_yac___white');

    const DarwinInitializationSettings initializationSettingsDarwin =
        DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        );

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsDarwin,
        );

    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) async {
        debugPrint(
          'NotificationService: Local Notification Tapped with action: ${response.actionId}, payload: ${response.payload}',
        );
        if (response.actionId == 'action_approve' ||
            response.actionId == 'action_reject') {
          await NotificationService.handleActionResponse(
            response.actionId!,
            response.payload,
          );
        } else if (response.payload != null) {
          _selectNotificationController.add(response.payload);
        }
      },
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    // Request Permissions (Android 13+)
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();

    // Load persistent processed IDs
    final prefs = await SharedPreferences.getInstance();
    final List<String> savedIds =
        prefs.getStringList('shown_notification_ids') ?? [];
    _processedIds.addAll(savedIds);
  }

  // 3. Polling Logic
  void startPolling() {
    debugPrint('NotificationService: startPolling called');
    // Prevent multiple timers
    if (_timer != null && _timer!.isActive) return;

    // Fetch immediately
    _fetchNotifications();

    // Start timer (every 5 minutes as fallback to Push Notifications)
    debugPrint('NotificationService: periodic polling set to 5 minutes');
    _timer = Timer.periodic(_pollingInterval, (timer) {
      _fetchNotifications();
    });
  }

  void stopPolling() {
    _timer?.cancel();
    _unreadCountController.close();
    _selectNotificationController.close();
    _notificationsStreamController.close();
  }

  // 4. Fetch API
  Future<void> fetchNow() async {
    if (_lastFetchTime != null &&
        DateTime.now().difference(_lastFetchTime!) <
            const Duration(seconds: 5)) {
      return;
    }
    await _fetchNotifications(force: true);
  }

  Future<void> _fetchNotifications({bool force = false}) async {
    // Throttling: prevent fetching too often
    if (!force &&
        _lastFetchTime != null &&
        DateTime.now().difference(_lastFetchTime!) <
            const Duration(minutes: 1)) {
      debugPrint('NotificationService: Skipping fetch (minimum 1m cooldown)');
      return;
    }

    try {
      debugPrint('NotificationService: Calling getNotifications...');
      final notifications = await getNotifications();
      _lastFetchTime = DateTime.now();

      debugPrint(
        'NotificationService: Await complete. Received ${notifications.length} items.',
      );
      _processNotifications(notifications);
    } catch (e, stackTrace) {
      debugPrint('Error polling notifications: $e\n$stackTrace');
    }
  }

  /// Public method to immediately refresh the badge count (e.g. after FCM arrives)
  Future<void> refreshBadge() async {
    try {
      final notifications = await getNotifications();
      if (!_unreadCountController.isClosed) {
        _unreadCountController.add(notifications.length);
      }
      if (!_notificationsStreamController.isClosed) {
        _notificationsStreamController.add(notifications);
      }
    } catch (e) {
      debugPrint('Error refreshing badge: $e');
    }
  }

  // Public method for UI
  Future<List<dynamic>> getNotifications() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userIdInt = prefs.getInt('userId');
      final userId = userIdInt?.toString();

      debugPrint('NotificationService: Fetching for UserId: $userId');

      if (userId == null) return [];

      final url = '${ApiConfig.baseUrl}/get_notifications.php?user_id=$userId';

      debugPrint('NotificationService: Request URL: $url');

      final response = await http
          .get(
            Uri.parse(url),
            headers: const {'Cache-Control': 'no-cache'},
          )
          .timeout(const Duration(seconds: 12));

      debugPrint('NotificationService: Response Code: ${response.statusCode}');
      debugPrint('NotificationService: Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          final rawData = data['data'];
          debugPrint(
            'NotificationService: Data type is ${rawData.runtimeType}',
          );
          if (rawData is List) {
            debugPrint(
              'NotificationService: Valid list found, returning ${rawData.length} items...',
            );
            return List<dynamic>.from(rawData);
          } else {
            debugPrint('NotificationService: Data is NOT a list!');
          }
        }
      }
    } catch (e) {
      debugPrint('Error fetching notifications: $e');
    }
    return [];
  }

  void _processNotifications(List<dynamic> notifications) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> savedIds =
        prefs.getStringList('shown_notification_ids') ?? [];
    _processedIds.addAll(savedIds);

    // Broadcast count for badge and notification stream
    if (!_unreadCountController.isClosed) {
      _unreadCountController.add(notifications.length);
    }
    if (!_notificationsStreamController.isClosed) {
      _notificationsStreamController.add(notifications);
    }

    for (var note in notifications) {
      String id = note['id'].toString();
      String title = note['title'] ?? 'Notification';
      String body = note['body'] ?? '';
      String? payload = jsonEncode(note);

      // Unique identifying hash for title+body as fallback
      String contentHash = 'hash_${title.hashCode}_${body.hashCode}';

      // Deduplicate: Don't show again if already processed
      if (!_processedIds.contains(id) && !_processedIds.contains(contentHash)) {
        debugPrint(
          'NotificationService: Polling found NEW notification ID: $id',
        );
        showLocalNotification(
          id: id,
          title: title,
          body: body,
          payload: payload,
        );

        // Save to persistent storage
        _processedIds.add(id);
        _processedIds.add(contentHash);
        await prefs.setStringList(
          'shown_notification_ids',
          _processedIds.toList(),
        );
      }
    }
  }

  /// Dismiss a single notification by its key (e.g. "asn_5", "inc_3")
  Future<void> dismissNotification(String notificationKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('userId')?.toString();
      if (userId == null) return;

      final url =
          '${ApiConfig.baseUrl}/dismiss_notification.php?user_id=$userId&notification_key=${Uri.encodeComponent(notificationKey)}';
      await http.get(Uri.parse(url));

      // Refresh badge count
      await refreshBadge();
    } catch (e) {
      debugPrint('Error dismissing notification: $e');
    }
  }

  Future<void> clearNotifications() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('userId')?.toString();
      if (userId == null) return;

      final url =
          '${ApiConfig.baseUrl}/delete_notifications.php?user_id=$userId';
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        debugPrint('NotificationService: All notifications cleared');
      }

      // Clear local processed IDs cache so badge resets
      _processedIds.clear();
      await prefs.remove('shown_notification_ids');

      // Broadcast 0 to reset the bell badge immediately
      if (!_unreadCountController.isClosed) {
        _unreadCountController.add(0);
      }
      if (!_notificationsStreamController.isClosed) {
        _notificationsStreamController.add([]);
      }
    } catch (e) {
      debugPrint('Error clearing notifications: $e');
    }
  }

  Future<void> showLocalNotification({
    required String id,

    required String title,
    required String body,
    String? payload,
  }) async {
    if (kIsWeb) return;
    // 1. Better Deduplication using Stable IDs
    String? stableKey;
    if (payload != null) {
      try {
        final data = jsonDecode(payload);
        // Handle FCM (using notification_id, meeting_id, or task_id) and API Polling (using id "asn_123", "meet_123")
        String rawId =
            data['notification_id']?.toString() ??
            data['meeting_id']?.toString() ??
            data['id']?.toString() ??
            data['task_id']?.toString() ??
            '';

        if (rawId.isNotEmpty) {
          // Normalize ID: "asn_123" -> "123", "meet_123" -> "123"
          final cleanedId = rawId
              .replaceAll('asn_', '')
              .replaceAll('upd_', '')
              .replaceAll('inc_', '')
              .replaceAll('meet_', '')
              .replaceAll('sched_rem_', '');
          stableKey = "stable_$cleanedId";
        }
      } catch (e) {
        debugPrint('Deduplication Parse Error: $e');
      }
    }

    // Falls back to content hash if no stable key found
    String contentHash = 'hash_${title.hashCode}_${body.hashCode}';

    // Shared deduplication check
    if (_processedIds.contains(id) ||
        _processedIds.contains(contentHash) ||
        (stableKey != null && _processedIds.contains(stableKey))) {
      debugPrint(
        'NotificationService: Skipping duplicate - ID: $id, Hash: $contentHash, Stable: $stableKey',
      );
      return;
    }

    // Mark as processed
    _processedIds.add(id);
    _processedIds.add(contentHash);
    if (stableKey != null) _processedIds.add(stableKey);

    // Also save to prefs for persistence
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('shown_notification_ids', _processedIds.toList());

    bool isActionablePermit = false;
    if (payload != null) {
      try {
        final data = jsonDecode(payload);
        final type = (data['type'] ?? '').toString().toLowerCase();
        final screen = (data['screen'] ?? '').toString().toLowerCase();
        final status = (data['status'] ?? '').toString();

        if (screen == 'approval' ||
            screen == 'permit_approval' ||
            screen == 'izin_santri' ||
            type == 'incoming' ||
            (type == 'permit' && status == 'Pending') ||
            data['actionable'] == true) {
          isActionablePermit = true;
        }
      } catch (_) {}
    }

    final AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
          'high_importance_channel', // Match main.dart & Manifest
          'High Importance Notifications', // Match main.dart
          channelDescription:
              'This channel is used for important notifications.',
          importance: Importance.max,
          priority: Priority.high,
          showWhen: true,
          icon: '@drawable/ic_stat_yac___white',
          color: const Color(0xFF1F3C88), // Blue Primary
          colorized: true,
          actions:
              isActionablePermit
                  ? const <AndroidNotificationAction>[
                    AndroidNotificationAction(
                      'action_approve',
                      '✅ Setujui',
                      showsUserInterface: false,
                      cancelNotification: true,
                    ),
                    AndroidNotificationAction(
                      'action_reject',
                      '❌ Tolak',
                      showsUserInterface: false,
                      cancelNotification: true,
                    ),
                  ]
                  : null,
        );

    const DarwinNotificationDetails darwinPlatformChannelSpecifics =
        DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        );

    final NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: darwinPlatformChannelSpecifics,
    );

    await flutterLocalNotificationsPlugin.show(
      id.hashCode,
      title,
      body,
      platformChannelSpecifics,
      payload: payload,
    );
  }

  /// Handler untuk aksi dari bilah notifikasi (Setujui / Tolak)
  static Future<void> handleActionResponse(
    String actionId,
    String? payload,
  ) async {
    if (payload == null) return;
    debugPrint(
      '⚡ Handling Actionable Notification: actionId=$actionId, payload=$payload',
    );

    try {
      final data = jsonDecode(payload);
      final String permitId =
          (data['permit_id'] ?? data['id'] ?? data['reference_id'] ?? '')
              .toString();
      if (permitId.isEmpty) return;

      final String screen = (data['screen'] ?? '').toString().toLowerCase();
      final String category = (data['category'] ?? '').toString().toLowerCase();
      final bool isSantri =
          screen == 'izin_santri' || category.contains('santri');
      final bool isApprove = actionId == 'action_approve';
      final String actionText = isApprove ? 'Disetujui' : 'Ditolak';

      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('userId');

      bool isSuccess = false;
      String feedbackMessage = '';

      if (isSantri) {
        // Approval izin santri via PerpulanganService
        final permitIdInt = int.tryParse(
          permitId.replaceAll(RegExp(r'[^0-9]'), ''),
        );
        if (permitIdInt != null) {
          final res = await PerpulanganService().updateStatus(
            permitIdInt,
            isApprove ? 'Approved' : 'Rejected',
          );
          isSuccess = res['success'] == true;
          feedbackMessage =
              res['message'] ?? 'Izin santri #$permitId berhasil $actionText';
        }
      } else {
        // Approval izin pegawai via action_permit.php
        final cleanPermitId = permitId.replaceAll(RegExp(r'[^0-9]'), '');
        final url = Uri.parse("${ApiConfig.baseUrl}/action_permit.php");
        final bodyData = jsonEncode({
          'user_id': userId,
          'approver_id': userId,
          'permit_id': cleanPermitId,
          'action': isApprove ? 'approve' : 'reject',
        });

        final response = await http
            .post(
              url,
              headers: {
                "Content-Type": "application/json",
                "Accept": "application/json",
              },
              body: bodyData,
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200 && response.body.isNotEmpty) {
          final res = jsonDecode(response.body);
          isSuccess = res['success'] == true;
          feedbackMessage =
              res['message'] ??
              'Izin pegawai #$cleanPermitId berhasil $actionText';
        }
      }

      // Tampilkan notifikasi feedback ringkas
      final FlutterLocalNotificationsPlugin fln =
          FlutterLocalNotificationsPlugin();
      const AndroidNotificationDetails feedbackDetails =
          AndroidNotificationDetails(
            'high_importance_channel',
            'High Importance Notifications',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@drawable/ic_stat_yac___white',
            color: Color(0xFF1F3C88),
          );

      await fln.show(
        DateTime.now().millisecondsSinceEpoch.remainder(100000),
        isSuccess ? '✅ Berhasil $actionText' : '❌ Gagal Memproses Aksi',
        feedbackMessage.isNotEmpty
            ? feedbackMessage
            : 'Status izin berhasil diperbarui.',
        const NotificationDetails(android: feedbackDetails),
      );

      // Dismiss notifikasi asli & refresh badge
      final notifKey = data['id']?.toString() ?? '';
      if (notifKey.isNotEmpty) {
        await NotificationService().dismissNotification(notifKey);
      }
      await NotificationService().refreshBadge();
    } catch (e) {
      debugPrint('⚠️ Error handling notification action: $e');
    }
  }
}
