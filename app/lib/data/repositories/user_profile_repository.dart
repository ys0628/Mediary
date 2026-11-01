import 'package:sqflite/sqflite.dart';
import '../database/app_database.dart';
import '../models/user_profile.dart';

class UserProfileRepository {
  // 있으면 덮어쓰고, 없으면 새로 만든다 (항상 id = 1)
  Future<void> save(UserProfile p) async {
    final db = await AppDatabase.instance.database;
    await db.insert('user_profile', p.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // 아직 입력 전이면 null
  Future<UserProfile?> get() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('user_profile', where: 'id = 1');
    return rows.isEmpty ? null : UserProfile.fromMap(rows.first);
  }
}