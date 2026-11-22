import 'drug.dart';

/// 약 정보를 가져오는 약속. 화면은 이것만 알고, 출처(mock/SQLite)는 모른다.
abstract class DrugRepository {
  Future<Drug?> getById(String id);

  /// 넘겨받은 id 순서 그대로 돌려준다. 없는 id는 건너뛴다.
  Future<List<Drug>> getByIds(List<String> ids);
}