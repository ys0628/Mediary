import '../data/models/intake_schedule.dart';

/// 알림 번호 규칙: 일정 ID × 10 + 요일 칸 (0 = 매일, 1~7 = 월~일)
class NotificationId {
  static const int everyDay = 0;

  /// Android 알림 번호 한도(약 21억) 안에 들어가는 최대 일정 ID
  static const int maxScheduleId = 214748364;

  static int make({required int scheduleId, int weekday = everyDay}) {
    if (scheduleId < 1 || scheduleId > maxScheduleId) {
      throw ArgumentError('잘못된 일정 ID: $scheduleId');
    }
    if (weekday < 0 || weekday > 7) {
      throw ArgumentError('잘못된 요일 칸: $weekday');
    }
    return scheduleId * 10 + weekday;
  }

  static ({int scheduleId, int weekday}) parse(int id) {
    if (id < 10) throw ArgumentError('잘못된 알림 번호: $id');
    return (scheduleId: id ~/ 10, weekday: id % 10);
  }

  /// 일정 하나에서 나올 수 있는 모든 알림 번호 (취소할 때 사용)
  static List<int> allFor(int scheduleId) =>
      List.generate(8, (w) => make(scheduleId: scheduleId, weekday: w));

  /// days 문자열("1,3,5") → 예약할 요일 칸 목록. 7일 전부면 [0](매일)
  static List<int> weekdaysToSchedule(String days) {
    final set = days
        .split(',')
        .map((s) => int.tryParse(s.trim()))
        .whereType<int>()
        .where((d) => d >= 1 && d <= 7)
        .toSet();
    if (set.isEmpty) throw ArgumentError('요일이 비어 있음: "$days"');
    if (set.length == 7) return [everyDay];
    return set.toList()..sort();
  }

  /// 일정 하나를 예약할 때 쓸 알림 번호 목록
  /// 예: 일정 15, days '1,3,5' → [151, 153, 155]
  static List<int> idsForSchedule(IntakeSchedule s) {
    if (s.id == null) throw ArgumentError('저장되지 않은 일정(id 없음)');
    return weekdaysToSchedule(s.days)
        .map((w) => make(scheduleId: s.id!, weekday: w))
        .toList();
  }

  /// '08:00' → (hour: 8, minute: 0)
  static ({int hour, int minute}) parseTime(String time) {
    final parts = time.split(':');
    if (parts.length != 2) throw ArgumentError('잘못된 시간 형식: "$time"');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      throw ArgumentError('잘못된 시간: "$time"');
    }
    return (hour: h, minute: m);
  }
}