import '../database/app_database.dart';
import '../models/intake_log.dart';

class IntakeLogRepository {
  Future<int> insert(IntakeLog log) async {
    final db = await AppDatabase.instance.database;
    return db.insert('intake_log', log.toMap()..remove('id'));
  }

  // 특정 날짜의 기록 조회 (캘린더용). date 예: '2026-11-01'
  Future<List<IntakeLog>> getByDate(String date) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'intake_log',
      where: 'scheduled_at LIKE ?',
      whereArgs: ['$date%'],
      orderBy: 'scheduled_at ASC',
    );
    return rows.map(IntakeLog.fromMap).toList();
  }

  // '먹었어요' 처리. 같은 약·같은 예정 시각 기록이 있으면 갱신, 없으면 새로 추가
  Future<void> markTaken({
    required int medicineId,
    required DateTime scheduledAt,
  }) async {
    final db = await AppDatabase.instance.database;

    // 초·밀리초를 버려서 같은 예정 시각이면 항상 같은 문자열이 되도록
    final scheduled = DateTime(
      scheduledAt.year,
      scheduledAt.month,
      scheduledAt.day,
      scheduledAt.hour,
      scheduledAt.minute,
    ).toIso8601String();
    final now = DateTime.now().toIso8601String();

    final updated = await db.update(
      'intake_log',
      {'taken_at': now, 'status': 'taken'},
      where: 'medicine_id = ? AND scheduled_at = ?',
      whereArgs: [medicineId, scheduled],
    );

    if (updated == 0) {
      await db.insert('intake_log', {
        'medicine_id': medicineId,
        'scheduled_at': scheduled,
        'taken_at': now,
        'status': 'taken',
      });
    }
  }
}