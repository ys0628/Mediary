import 'package:flutter/foundation.dart';

import '../core/models/drug.dart';
import 'drug_api.dart';

/// 바코드 → 약 상세 화면(DrugDetailScreen)에 넘길 약 정보
///
/// 1) 서버에서 약 정보를 받는다 (GET /api/barcode/:barcode)
/// 2) 쉬운 설명이 아직 없으면 만들어 달라고 요청한다. 식약처 정보가 이 바코드의 약으로
///    확인된 경우(detail = included)에만 서버가 만들어 준다. 몇 초 걸리고, 실패하면 원문으로 보여 준다.
///
/// onProgress: 화면에 띄울 진행 안내 ("약 정보를 불러오는 중이에요…" 등)
/// 서버 오류(의약품 없음, 연결 실패 등)는 DrugApiException 으로 던진다.
Future<Drug> lookupDrugByBarcode(
  String barcode, {
  DrugApi? api,
  void Function(String message)? onProgress,
}) async {
  final client = api ?? DrugApi();

  onProgress?.call('약 정보를 불러오는 중이에요…');
  final doc = await client.lookupBarcode(barcode);
  final found = Drug.fromJson(doc);

  var easyText = found.easyText;
  final lookup = doc['lookup'];
  if (easyText == null && lookup is Map && lookup['detail'] == 'included') {
    onProgress?.call('쉬운 설명을 만드는 중이에요…');
    try {
      easyText = await client.fetchEasyText(barcode);
    } catch (e) {
      debugPrint('[바코드 조회] 쉬운 설명 받기 실패(원문으로 표시): $e');
    }
  }

  // 병용금기(taboo)는 빼고 넘긴다: 상세 화면의 '주의사항'이 서버 데이터를 가공 없이 글자로 찍어서
  // 알아보기 어렵다. 병용금기 표시는 따로 만든다.
  return Drug(
    id: found.id,
    name: found.name,
    imageUrl: found.imageUrl,
    useMethod: found.useMethod,
    easyText: easyText,
    shape: found.shape,
    color: found.color,
    printFront: found.printFront,
  );
}
