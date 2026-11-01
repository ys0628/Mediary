import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._internal();
  AppDatabase._internal();

  Database? _db;

  Future<Database> get database async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'medi_app.db');
    return openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE medicine (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            item_seq TEXT NOT NULL,
            name TEXT NOT NULL,
            dose TEXT,
            start_date TEXT,
            end_date TEXT,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE intake_log (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            medicine_id INTEGER NOT NULL,
            scheduled_at TEXT NOT NULL,
            taken_at TEXT,
            status TEXT NOT NULL,
            FOREIGN KEY (medicine_id) REFERENCES medicine(id) ON DELETE CASCADE
          )
        ''');
        await db.execute('''
          CREATE TABLE intake_schedule (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            medicine_id INTEGER NOT NULL,
            time TEXT NOT NULL,
            days TEXT NOT NULL,
            FOREIGN KEY (medicine_id) REFERENCES medicine(id) ON DELETE CASCADE
           )
          ''');
        await db.execute('''
          CREATE TABLE user_profile (
            id INTEGER PRIMARY KEY,
            birth_year INTEGER,
            is_pregnant INTEGER NOT NULL DEFAULT 0
          )
        ''');
      },
    );
  }
}