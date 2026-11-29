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
      version: 4,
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
            easy_text TEXT,
            image TEXT,
            shape TEXT,
            color TEXT,
            print_front TEXT,
            use_method TEXT,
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
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE medicine ADD COLUMN easy_text TEXT');
          await db.execute('ALTER TABLE medicine ADD COLUMN image TEXT');
          await db.execute('ALTER TABLE medicine ADD COLUMN shape TEXT');
          await db.execute('ALTER TABLE medicine ADD COLUMN color TEXT');
        }
        if (oldVersion < 4) {
          // 3: 앞면 각인 (서버 appearance.printFront)
          // 4: 원문 복용법 (서버 guide.useMethod)
          // 개발 중 버전 3 에 print_front 만 추가된 DB가 있어, 두 칸 모두 없는 것만 추가한다
          await _addColumnIfMissing(db, 'medicine', 'print_front', 'TEXT');
          await _addColumnIfMissing(db, 'medicine', 'use_method', 'TEXT');
        }
      },
    );
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String type,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    if (cols.any((c) => c['name'] == column)) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
  }
}
