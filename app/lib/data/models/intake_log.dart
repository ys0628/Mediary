class IntakeLog {
  final int? id;
  final int medicineId;
  final String scheduledAt;   // 예정 시각 (ISO 8601)
  final String? takenAt;      // 실제 복용 시각, 안 먹었으면 null
  final String status;        // 'taken' / 'missed' / 'skipped'

  IntakeLog({
    this.id,
    required this.medicineId,
    required this.scheduledAt,
    this.takenAt,
    required this.status,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'medicine_id': medicineId,
        'scheduled_at': scheduledAt,
        'taken_at': takenAt,
        'status': status,
      };

  factory IntakeLog.fromMap(Map<String, dynamic> m) => IntakeLog(
        id: m['id'] as int?,
        medicineId: m['medicine_id'] as int,
        scheduledAt: m['scheduled_at'] as String,
        takenAt: m['taken_at'] as String?,
        status: m['status'] as String,
      );
}