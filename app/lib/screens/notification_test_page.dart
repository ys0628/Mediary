import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../utils/notification_payload.dart';
import 'package:sqflite/sqflite.dart';
import '../data/database/app_database.dart';
import '../data/repositories/intake_log_repository.dart';
import '../services/intake_actions.dart';
import '../data/repositories/medicine_repository.dart';

class NotificationTestPage extends StatefulWidget {
  const NotificationTestPage({super.key});

  @override
  State<NotificationTestPage> createState() => _NotificationTestPageState();
}

class _NotificationTestPageState extends State<NotificationTestPage> {
  final _service = NotificationService.instance;
  String _permission = '권한 상태 미확인';
  final List<String> _log = [];

  void _addLog(String text) {
    if (!mounted) return;
    final now = TimeOfDay.now().format(context);
    setState(() => _log.insert(0, '[$now] $text'));
  }

  Future<void> _requestNotification() async {
    final granted = await _service.requestNotificationPermission();
    _addLog('알림 권한: ${granted ? "허용" : "거부"}');
    await _refreshPermission();
  }

  Future<void> _requestExact() async {
    await _service.requestExactAlarmPermission();
    _addLog('정확한 알람 설정 화면 열림 → 허용 후 돌아와서 "권한 상태 확인"');
  }

  Future<void> _refreshPermission() async {
    final exact = await _service.canScheduleExact();
    setState(() => _permission = '정확한 알람: ${exact ? "허용됨" : "꺼져 있음"}');
  }

  Future<void> _schedule(int id, String label, Duration delay) async {
    try {
      final when = await _service.scheduleAfter(
        id: id,
        delay: delay,
        title: '[테스트 $label] 복약 알림',
        payload: NotificationPayload(scheduleId: id).encode(),
      );
      if (!mounted) return;
      _addLog('알림 $label 예약 → ${TimeOfDay.fromDateTime(when).format(context)}');
    } catch (e) {
      if (!mounted) return;
      _addLog('알림 $label 예약 실패: $e');
    }
  }

  Future<void> _showPending() async {
    final list = await _service.pending();
    _addLog('예약된 알림 ${list.length}개: ${list.map((p) => p.id).join(", ")}');
  }

  Future<void> _cancelAll() async {
    await _service.cancelAll();
    _addLog('모든 알림 취소');
  }

  // 임시: 일정 1번(약 1번, 현재 시각, 매일) 만들기
  Future<void> _createTestSchedule() async {
    final db = await AppDatabase.instance.database;
    final now = DateTime.now();
    final hhmm = '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}';
    await db.insert(
      'intake_schedule',
      {'id': 1, 'medicine_id': 1, 'time': hhmm, 'days': '1,2,3,4,5,6,7'},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _addLog('테스트 일정 1 생성: 약 1, $hhmm');
  }

  // 임시: 오늘 복용 기록 보기
  Future<void> _showTodayLogs() async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final logs = await IntakeLogRepository().getByDate(today);
    _addLog('오늘 기록 ${logs.length}개: '
        '${logs.map((l) => l.toMap()).toList()}');
  }

  // 임시: payload로 어떤 약들이 나오는지 확인
  Future<void> _resolveTest() async {
    final payload = const NotificationPayload(scheduleId: 1).encode();
    final target = await resolveIntakeTarget(payload);
    if (target == null) {
      _addLog('대상 없음 (테스트 일정을 먼저 만드세요)');
      return;
    }
    final meds = await MedicineRepository().getByIds(target.medicineIds);
    _addLog('일정 ${target.scheduleId} → 예정 ${target.scheduledAt}, '
        '약: ${meds.map((m) => m.name).toList()}');
  }

  String _describe(String? raw) {
    if (raw == null) return '없음';
    final p = NotificationPayload.decode(raw);
    return p == null ? '알 수 없는 형식 ($raw)' : '일정 ID ${p.scheduleId}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('복약 알림 테스트')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('앱 실행 원인 알림: ${_describe(_service.launchPayload)}'),
            ValueListenableBuilder<String?>(
              valueListenable: _service.tappedPayload,
              builder: (_, value, _) =>
                  Text('실행 중 탭한 알림: ${_describe(value)}'),
            ),
            const Divider(height: 32),
            Text(_permission, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _requestNotification,
              child: const Text('1. 알림 권한 요청'),
            ),
            ElevatedButton(
              onPressed: _requestExact,
              child: const Text('2. 정확한 알람 권한 설정'),
            ),
            OutlinedButton(
              onPressed: _refreshPermission,
              child: const Text('권한 상태 확인'),
            ),
            const Divider(height: 32),
            ElevatedButton(
              onPressed: () => _schedule(1, 'A', const Duration(minutes: 1)),
              child: const Text('알림 A: 1분 뒤 (앱 종료 테스트)'),
            ),
            ElevatedButton(
              onPressed: () => _schedule(2, 'B', const Duration(minutes: 5)),
              child: const Text('알림 B: 5분 뒤 (재부팅 테스트)'),
            ),
            OutlinedButton(
              onPressed: _showPending,
              child: const Text('예약 목록 확인'),
            ),
            OutlinedButton(
              onPressed: _cancelAll,
              child: const Text('모든 알림 취소'),
            ),
            const Divider(height: 32),
            ElevatedButton(
              onPressed: _createTestSchedule,
              child: const Text('테스트 일정 만들기 (먼저 누르기)'),
            ),
            OutlinedButton(
              onPressed: _showTodayLogs,
              child: const Text('오늘 복용 기록 보기'),
            ),
            OutlinedButton(
              onPressed: _resolveTest,
              child: const Text('payload로 약 조회'),
            ),
            const Divider(height: 32),
            const Text('기록', style: TextStyle(fontWeight: FontWeight.bold)),
            ..._log.map((l) => Text(l)),
          ],
        ),
      ),
    );
  }
}