import 'package:flutter/foundation.dart';

import '../data/models/medicine.dart';
import '../data/repositories/medicine_repository.dart';
import 'drug_api.dart';

/// 바코드로 서버에서 약 정보를 받아 medicine 테이블에 저장(이미 있으면 갱신)하고, 저장된 약을 돌려준다.
/// 서버 오류(바코드 오류, 의약품 없음, 서버 연결 실패 등)는 DrugApiException 으로 던진다.
Future<Medicine> importMedicineByBarcode(
  String barcode, {
  DrugApi? api,
  MedicineRepository? repo,
}) async {
  final client = api ?? DrugApi();
  final repository = repo ?? MedicineRepository();

  final doc = await client.lookupBarcode(barcode.trim());

  // 쉬운 설명이 아직 없으면 한 번 만들어 달라고 요청한다.
  // 식약처 정보가 이 바코드의 약으로 확인된 경우(detail = included)에만 서버가 만들어 준다.
  // 실패해도(Gemini 키 없음 등) 약 저장은 계속한다.
  final guide = doc['guide'];
  final lookup = doc['lookup'];
  final included = lookup is Map && lookup['detail'] == 'included';
  if (guide is Map<String, dynamic> && guide['easyText'] == null && included) {
    try {
      final easy = await client.fetchEasyText(barcode.trim());
      if (easy != null) guide['easyText'] = easy;
    } catch (e) {
      debugPrint('[약 저장] 쉬운 설명 받기 실패(원문 복용법으로 표시): $e');
    }
  }

  final medicine = Medicine.fromDrugJson(doc);
  final id = await repository.upsertByItemSeq(medicine);
  final stored = await repository.getById(id);
  if (stored == null) throw StateError('약을 저장하지 못했어요: $barcode');
  return stored;
}
