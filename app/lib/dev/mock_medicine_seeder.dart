import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../data/models/medicine.dart';
import '../data/repositories/medicine_repository.dart';

/// assets/mock/drugs_mock.json 의 약을 medicine 테이블에 넣는다(이미 있으면 갱신).
/// 서버 바코드 조회가 연결되면 같은 자리에서 서버 응답을 Medicine.fromDrugJson 으로 저장하면 된다.
/// 저장된 약(DB id 포함)을 파일 순서대로 돌려준다.
Future<List<Medicine>> seedMockMedicines() async {
  final raw = await rootBundle.loadString('assets/mock/drugs_mock.json');
  final list = jsonDecode(raw) as List<dynamic>;
  final repo = MedicineRepository();

  final saved = <Medicine>[];
  for (final e in list) {
    final m = Medicine.fromDrugJson(e as Map<String, dynamic>);
    final id = await repo.upsertByItemSeq(m);
    final stored = await repo.getById(id);
    if (stored != null) saved.add(stored);
  }
  return saved;
}
