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

  Future<Medicine?> getByItemSeq(String itemSeq) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'medicine',
      where: 'item_seq = ?',
      whereArgs: [itemSeq],
      limit: 1,
    );
    return rows.isEmpty ? null : Medicine.fromMap(rows.first);
  }

  /// 같은 품목기준코드의 약이 있으면 약 정보(이름·설명·생김새)만 갱신, 없으면 새로 저장. 약 id 를 돌려준다.
  /// 복용량·기간·등록일처럼 사용자가 정한 값은 건드리지 않는다.
  Future<int> upsertByItemSeq(Medicine m) async {
    final existing = await getByItemSeq(m.itemSeq);
    if (existing == null) return insert(m);
    final db = await AppDatabase.instance.database;
    await db.update(
      'medicine',
      {
        'name': m.name,
        'easy_text': m.easyText,
        'image': m.image,
        'shape': m.shape,
        'color': m.color,
        'print_front': m.printFront,
        'use_method': m.useMethod,
      },
      where: 'id = ?',
      whereArgs: [existing.id],
    );
    return existing.id!;
  }
}
