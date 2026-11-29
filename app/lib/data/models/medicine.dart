class Medicine {
  final int? id; // 저장 전에는 null, 저장 후 DB가 번호를 붙여줌
  final String itemSeq; // 서버의 품목기준코드
  final String name;
  final String? dose;
  final String? startDate;
  final String? endDate;
  final String? easyText;
  final String? image;
  final String? shape;
  final String? color;
  final String? printFront; // 앞면 각인
  final String? useMethod; //  원문 복용법 (쉬운 설명이 없을 때 표시)
  final String createdAt;

  Medicine({
    this.id,
    required this.itemSeq,
    required this.name,
    this.dose,
    this.startDate,
    this.endDate,
    this.easyText,
    this.image,
    this.shape,
    this.color,
    this.printFront,
    this.useMethod,
    String? createdAt,
  }) : createdAt = createdAt ?? DateTime.now().toIso8601String();

  Map<String, dynamic> toMap() => {
    'id': id,
    'item_seq': itemSeq,
    'name': name,
    'dose': dose,
    'start_date': startDate,
    'end_date': endDate,
    'easy_text': easyText,
    'image': image,
    'shape': shape,
    'color': color,
    'print_front': printFront,
    'use_method': useMethod,
    'created_at': createdAt,
  };

  /// 서버 바코드 조회 응답(GET /api/barcode/:barcode) 한 건 → Medicine.
  /// assets/mock/drugs_mock.json 도 같은 모양이다.
  factory Medicine.fromDrugJson(Map<String, dynamic> json) {
    final basic = (json['basic'] as Map<String, dynamic>?) ?? const {};
    final guide = (json['guide'] as Map<String, dynamic>?) ?? const {};
    final appearance =
        (json['appearance'] as Map<String, dynamic>?) ?? const {};
    return Medicine(
      itemSeq: json['itemSeq'] as String,
      name: json['itemName'] as String,
      easyText: guide['easyText'] as String?,
      image: basic['image'] as String?,
      shape: appearance['shape'] as String?,
      color: appearance['color'] as String?,
      printFront: appearance['printFront'] as String?,
      useMethod: guide['useMethod'] as String?,
    );
  }

  factory Medicine.fromMap(Map<String, dynamic> m) => Medicine(
    id: m['id'] as int?,
    itemSeq: m['item_seq'] as String,
    name: m['name'] as String,
    dose: m['dose'] as String?,
    startDate: m['start_date'] as String?,
    endDate: m['end_date'] as String?,
    easyText: m['easy_text'] as String?,
    image: m['image'] as String?,
    shape: m['shape'] as String?,
    color: m['color'] as String?,
    printFront: m['print_front'] as String?,
    useMethod: m['use_method'] as String?,
    createdAt: m['created_at'] as String,
  );
}
