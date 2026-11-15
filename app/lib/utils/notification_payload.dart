import 'dart:convert';
import 'notification_id.dart';

/// 알림에 담는 정보. 반복 알림은 매번 같은 payload로 울리므로 날짜는 넣지 않음
class NotificationPayload {
  final int scheduleId;
  const NotificationPayload({required this.scheduleId});

  String encode() => jsonEncode({'type': 'intake', 'scheduleId': scheduleId});

  /// 형식이 맞지 않으면 null (테스트 알림 등)
  static NotificationPayload? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map || m['type'] != 'intake') return null;
      final id = m['scheduleId'];
      if (id is! int || id < 1) return null;
      return NotificationPayload(scheduleId: id);
    } catch (_) {
      return null;
    }
  }
}

/// 알림을 누른 시각(now) 기준, 이 일정의 가장 최근 예정 시각
/// 예: 매일 23:00 일정을 00:30에 누름 → 어제 23:00
DateTime resolveScheduledAt({
  required DateTime now,
  required String time,
  required String days,
}) {
  final t = NotificationId.parseTime(time);
  final weekdays = NotificationId.weekdaysToSchedule(days);
  final everyDay = weekdays.contains(NotificationId.everyDay);

  for (var back = 0; back <= 7; back++) {
    final candidate =
        DateTime(now.year, now.month, now.day - back, t.hour, t.minute);
    if (candidate.isAfter(now)) continue;
    if (everyDay || weekdays.contains(candidate.weekday)) return candidate;
  }
  throw StateError('예정 시각을 찾지 못함: $time, $days');
}