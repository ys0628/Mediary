import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import '../core/models/drug.dart';
import '../core/models/drug_repository.dart';

/// assets/mock/drugs_mock.json 에서 약 정보를 읽는 임시 구현.
/// 팀원 A의 SQLite 조회가 완성되면 이 자리를 그 구현으로 바꾼다.
class MockDrugRepository implements DrugRepository {
  List<Drug>? _cache;

  Future<List<Drug>> _load() async {
    final cached = _cache;
    if (cached != null) return cached;

    final text = await rootBundle.loadString('assets/mock/drugs_mock.json');
    final list = jsonDecode(text) as List<dynamic>;
    final drugs = list
        .map((e) => Drug.fromJson(e as Map<String, dynamic>))
        .toList();
    _cache = drugs;
    return drugs;
  }

  @override
  Future<Drug?> getById(String id) async {
    final drugs = await _load();
    for (final d in drugs) {
      if (d.id == id) return d;
    }
    return null;
  }

  @override
  Future<List<Drug>> getByIds(List<String> ids) async {
    final drugs = await _load();
    final byId = {for (final d in drugs) d.id: d};
    return ids.map((id) => byId[id]).whereType<Drug>().toList();
  }
}