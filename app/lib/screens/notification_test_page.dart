import 'package:flutter/material.dart';
import '../services/notification_service.dart';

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
      );
      if (!mounted) return; // ← 추가: 화면이 닫혔으면 중단
      _addLog('알림 $label 예약 → ${TimeOfDay.fromDateTime(when).format(context)}');
    } catch (e) {
      if (!mounted) return; // ← 추가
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('복약 알림 테스트')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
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
            onPressed: () => _schedule(1, 'A', const Duration(minutes: 2)),
            child: const Text('알림 A: 2분 뒤 (앱 종료 테스트)'),
          ),
          ElevatedButton(
            onPressed: () => _schedule(2, 'B', const Duration(minutes: 15)),
            child: const Text('알림 B: 15분 뒤 (재부팅 테스트)'),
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
          const Text('기록', style: TextStyle(fontWeight: FontWeight.bold)),
          ..._log.map((l) => Text(l)),
        ],
      ),
    );
  }
}