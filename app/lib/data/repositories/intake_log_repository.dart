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
}