import '../database/app_database.dart';
import '../models/medicine.dart';

class MedicineRepository {
  Future<int> insert(Medicine m) async {
    final db = await AppDatabase.instance.database;
    return db.insert('medicine', m.toMap()..remove('id'));
  }

  Future<List<Medicine>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('medicine', orderBy: 'created_at DESC');
    return rows.map(Medicine.fromMap).toList();
  }

  Future<int> delete(int id) async {
    final db = await AppDatabase.instance.database;
    return db.delete('medicine', where: 'id = ?', whereArgs: [id]);
  }

  Future<Medicine?> getById(int id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'medicine',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Medicine.fromMap(rows.first);
  }
  
  Future<List<Medicine>> getByIds(List<int> ids) async {
    if (ids.isEmpty) return [];
    final db = await AppDatabase.instance.database;
    final placeholders = List.filled(ids.length, '?').join(',');
    final rows = await db.query(
      'medicine',
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
    return rows.map(Medicine.fromMap).toList();
  }
}