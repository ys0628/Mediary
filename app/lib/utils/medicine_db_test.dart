import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../data/database/app_database.dart';
import '../data/models/medicine.dart';
import '../data/repositories/medicine_repository.dart';
import 'package:sqflite/sqflite.dart';

/// DB 출력 테스트 (flutter run -t lib/main_db_test.dart)
Future<void> runMedicineDbTest() async {
  final db = await AppDatabase.instance.database;

  // ① DB 버전과 medicine 컬럼 확인 (onUpgrade / onCreate 검증)
  debugPrint('[DB TEST] version = ${await db.getVersion()}');
  final cols = await db.rawQuery('PRAGMA table_info(medicine)');
  debugPrint('[DB TEST] columns = ${cols.map((c) => c['name']).toList()}');

  // ② 목업 JSON 읽어서 insert
  final raw = await rootBundle.loadString('assets/mock/drugs_mock.json');
  final list = jsonDecode(raw) as List;
  final repo = MedicineRepository();
  final ids = <int>[];

  for (final d in list) {
    final m = Medicine(
      itemSeq: d['itemSeq'],
      name: d['itemName'],
      easyText: d['guide']?['easyText'],
      image: d['basic']?['image'],
      shape: d['appearance']?['shape'],
      color: d['appearance']?['color'],
    );
    ids.add(await repo.insert(m));
  }
  debugPrint('[DB TEST] inserted ids = $ids');

  // ③ getById로 꺼내서 출력
  for (final id in ids) {
    final m = await repo.getById(id);
    debugPrint('[DB TEST] id=$id name=${m?.name} '
        'easyText=${m?.easyText} image=${m?.image} '
        'shape=${m?.shape} color=${m?.color}');
  }

  // ④ 없는 id
  debugPrint('[DB TEST] getById(9999) = ${await repo.getById(9999)}');

  // ⑤ getByIds (순서 확인용으로 일부러 거꾸로 넘김)
  final many = await repo.getByIds(ids.reversed.toList());
  debugPrint('[DB TEST] getByIds order = ${many.map((m) => m.id).toList()}');
}