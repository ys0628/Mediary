import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'intake_actions.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  /// 앱이 꺼져 있다가 알림으로 켜졌다면 그 payload
  String? launchPayload;

  /// 앱이 켜져 있을 때 알림을 누르면 여기에 payload가 들어옴
  final ValueNotifier<String?> tappedPayload = ValueNotifier(null);

  /// 앱이 켜져 있을 때 알림을 누를 때마다 payload 가 흘러나옴.
  /// (ValueNotifier 는 같은 알림을 두 번 누르면 알리지 않으므로 화면 이동에는 이것을 쓴다)
  final StreamController<String?> _taps = StreamController.broadcast();
  Stream<String?> get taps => _taps.stream;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'medication_reminder', // 채널 ID
      '복약 알림', // 채널 이름 (폰 설정 화면에 보임)
      channelDescription: '약 복용 시간을 알려 줍니다',
      importance: Importance.max,
      priority: Priority.high,
      actions: <AndroidNotificationAction>[
      AndroidNotificationAction('taken', '먹었어요', cancelNotification: true),
      ],
    ),
  );

  /// 앱 시작 시 한 번 호출
  Future<void> init() async {
    // 1) 시간대 설정
    tz.initializeTimeZones();
    try {
      final timezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezone.identifier));
    } catch (e) {
      debugPrint('시간대 확인 실패, Asia/Seoul로 설정: $e');
      tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
    }

    // 2) 플러그인 초기화
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        if (response.actionId == 'taken') {
          debugPrint('[FG] 먹었어요: ${response.payload}');
          recordTakenFromPayload(response.payload);
          return;
        }
        debugPrint('알림 탭(실행 중): ${response.payload}');
        tappedPayload.value = response.payload;
        _taps.add(response.payload);
      },
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    // 앱이 알림 때문에 켜졌는지 확인
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp ?? false) {
      launchPayload = details!.notificationResponse?.payload;
      debugPrint('알림으로 앱 실행: $launchPayload');
    }
  }

  /// 알림 표시 권한 요청 (Android 13+)
  Future<bool> requestNotificationPermission() async =>
      await _android?.requestNotificationsPermission() ?? false;

  /// 정확한 알람 권한이 있는지 확인
  Future<bool> canScheduleExact() async =>
      await _android?.canScheduleExactNotifications() ?? false;

  /// 정확한 알람 권한 설정 화면 열기
  Future<void> requestExactAlarmPermission() async {
    await _android?.requestExactAlarmsPermission();
  }

  /// 지금으로부터 delay 뒤에 알림 예약, 예정 시각을 돌려줌
  Future<tz.TZDateTime> scheduleAfter({
    required int id,
    required Duration delay,
    required String title,
    required String payload,
  }) async {
    final when = tz.TZDateTime.now(tz.local).add(delay);
    final hhmm =
        '${when.hour}:${when.minute.toString().padLeft(2, '0')}';

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: '약 드실 시간이에요 (예정 시각 $hhmm)',
      scheduledDate: when,
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: payload,
    );
    return when;
  }

  Future<List<PendingNotificationRequest>> pending() =>
      _plugin.pendingNotificationRequests();

  Future<void> cancelAll() => _plugin.cancelAll();
}

@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  if (response.actionId == 'taken') {
    DartPluginRegistrant.ensureInitialized();
    debugPrint('[BG] 먹었어요: ${response.payload}');
    await recordTakenFromPayload(response.payload);
  }
}