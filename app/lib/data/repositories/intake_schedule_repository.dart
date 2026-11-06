import '../database/app_database.dart';
import '../models/intake_schedule.dart';

class IntakeScheduleRepository {
  Future<int> insert(IntakeSchedule s) async {
    final db = await AppDatabase.instance.database;
    return db.insert('intake_schedule', s.toMap()..remove('id'));
  }

  Future<List<IntakeSchedule>> getByMedicine(int medicineId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'intake_schedule',
      where: 'medicine_id = ?',
      whereArgs: [medicineId],
      orderBy: 'time ASC',
    );
    return rows.map(IntakeSchedule.fromMap).toList();
  }

  Future<int> delete(int id) async {
    final db = await AppDatabase.instance.database;
    return db.delete('intake_schedule', where: 'id = ?', whereArgs: [id]);
  }
}