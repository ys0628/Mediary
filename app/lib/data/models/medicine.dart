class Medicine {
  final int? id;           // 저장 전에는 null, 저장 후 DB가 번호를 붙여줌
  final String itemSeq;    // 서버의 품목기준코드
  final String name;
  final String? dose;
  final String? startDate;
  final String? endDate;
  final String? easyText;
  final String? image;
  final String? shape;
  final String? color;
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
        'created_at': createdAt,
      };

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
        createdAt: m['created_at'] as String,
      );
}