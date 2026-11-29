import '../../data/models/medicine.dart';

/// 약 하나의 정보. drugs_mock.json 한 항목과 같은 모양.
class Drug {
  final String id; //          itemSeq (품목기준코드, 문자열)
  final String name; //        itemName
  final String? imageUrl; //   basic.image
  final String? useMethod; //  guide.useMethod (원문 복용법)
  final String? easyText; //   guide.easyText (쉬운 설명)
  final String? shape; //      appearance.shape
  final String? color; //      appearance.color
  final String? printFront; // appearance.printFront
  final List<dynamic> taboo; // dur.taboo (null이면 빈 목록)

  const Drug({
    required this.id,
    required this.name,
    this.imageUrl,
    this.useMethod,
    this.easyText,
    this.shape,
    this.color,
    this.printFront,
    this.taboo = const [],
  });

  /// 쉬운 설명이 실제로 있는지 (null이거나 빈 글자면 false)
  bool get hasEasyText => easyText != null && easyText!.trim().isNotEmpty;

  /// 내 약(DB에 저장된 약) → 화면용 약 정보. 병용금기는 저장하지 않아 빈 목록
  factory Drug.fromMedicine(Medicine m) => Drug(
    id: m.itemSeq,
    name: m.name,
    imageUrl: m.image,
    useMethod: m.useMethod,
    easyText: m.easyText,
    shape: m.shape,
    color: m.color,
    printFront: m.printFront,
  );

  factory Drug.fromJson(Map<String, dynamic> json) {
    final basic = (json['basic'] as Map<String, dynamic>?) ?? {};
    final guide = (json['guide'] as Map<String, dynamic>?) ?? {};
    final appearance = (json['appearance'] as Map<String, dynamic>?) ?? {};
    final dur = (json['dur'] as Map<String, dynamic>?) ?? {};

    return Drug(
      id: json['itemSeq'] as String,
      name: json['itemName'] as String,
      imageUrl: basic['image'] as String?,
      useMethod: guide['useMethod'] as String?,
      easyText: guide['easyText'] as String?,
      shape: appearance['shape'] as String?,
      color: appearance['color'] as String?,
      printFront: appearance['printFront'] as String?,
      taboo: (dur['taboo'] as List<dynamic>?) ?? const [],
    );
  }
}
