class IntakeSchedule {
  final int? id;
  final int medicineId;
  final String time;   // '08:00'
  final String days;   // '1,2,3,4,5,6,7'

  IntakeSchedule({
    this.id,
    required this.medicineId,
    required this.time,
    required this.days,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'medicine_id': medicineId,
        'time': time,
        'days': days,
      };

  factory IntakeSchedule.fromMap(Map<String, dynamic> m) => IntakeSchedule(
        id: m['id'] as int?,
        medicineId: m['medicine_id'] as int,
        time: m['time'] as String,
        days: m['days'] as String,
      );
}