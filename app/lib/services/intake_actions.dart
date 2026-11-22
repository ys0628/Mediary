import 'package:flutter/foundation.dart';
import '../data/database/app_database.dart';
import '../data/repositories/intake_log_repository.dart';
import '../utils/notification_payload.dart';

/// 알림 하나가 가리키는 복용 대상 (어떤 일정, 언제, 어떤 약들)
class IntakeTarget {
  final int scheduleId;
  final DateTime scheduledAt;
  final List<int> medicineIds;

  const IntakeTarget({
    required this.scheduleId,
    required this.scheduledAt,
    required this.medicineIds,
  });
}

/// payload → 일정 id → 약 id 목록 + 예정 시각. 찾을 수 없으면 null
Future<IntakeTarget?> resolveIntakeTarget(String? payload) async {
  final p = NotificationPayload.decode(payload);
  if (p == null) {
    debugPrint('[INTAKE] payload 형식이 아님: $payload');
    return null;
  }

  final db = await AppDatabase.instance.database;
  final rows = await db.query(
    'intake_schedule',
    where: 'id = ?',
    whereArgs: [p.scheduleId],
    limit: 1,
  );
  if (rows.isEmpty) {
    debugPrint('[INTAKE] 일정 없음: ${p.scheduleId}');
    return null;
  }

  final s = rows.first;
  return IntakeTarget(
    scheduleId: p.scheduleId,
    scheduledAt: resolveScheduledAt(
      now: DateTime.now(),
      time: s['time'] as String,
      days: s['days'] as String,
    ),
    medicineIds: [s['medicine_id'] as int],
  );
}

/// 알림 payload로 '먹었어요' 기록 저장. 성공하면 true
Future<bool> recordTakenFromPayload(String? payload) async {
  final target = await resolveIntakeTarget(payload);
  if (target == null) return false;

  for (final id in target.medicineIds) {
    await IntakeLogRepository().markTaken(
      medicineId: id,
      scheduledAt: target.scheduledAt,
    );
  }
  debugPrint('[TAKEN] 저장 완료: 일정 ${target.scheduleId}, '
      '약 ${target.medicineIds}, 예정 ${target.scheduledAt}');
  return true;
}