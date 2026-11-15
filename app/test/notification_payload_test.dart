import 'package:flutter_test/flutter_test.dart';
import 'package:mediary/utils/notification_payload.dart';

void main() {
  group('NotificationPayload', () {
    test('만들고 풀면 같은 일정 ID', () {
      final raw = const NotificationPayload(scheduleId: 15).encode();
      expect(NotificationPayload.decode(raw)?.scheduleId, 15);
    });

    test('형식이 다른 값은 null', () {
      expect(NotificationPayload.decode('test:1'), isNull);
      expect(NotificationPayload.decode(null), isNull);
      expect(NotificationPayload.decode('{"type":"other"}'), isNull);
    });
  });

  // 2026-11-16은 월요일, 11-17은 화요일
  group('resolveScheduledAt', () {
    test('예정 시각 직후에 누르면 오늘', () {
      final r = resolveScheduledAt(
          now: DateTime(2026, 11, 16, 8, 5), time: '08:00', days: '1,2,3,4,5,6,7');
      expect(r, DateTime(2026, 11, 16, 8, 0));
    });

    test('자정 넘어 누르면 어제 복용분', () {
      final r = resolveScheduledAt(
          now: DateTime(2026, 11, 17, 0, 30), time: '23:00', days: '1,2,3,4,5,6,7');
      expect(r, DateTime(2026, 11, 16, 23, 0));
    });

    test('정각에 누르면 오늘', () {
      final r = resolveScheduledAt(
          now: DateTime(2026, 11, 16, 8, 0), time: '08:00', days: '1,2,3,4,5,6,7');
      expect(r, DateTime(2026, 11, 16, 8, 0));
    });

    test('월·수·금 일정을 화요일에 누르면 월요일 복용분', () {
      final r = resolveScheduledAt(
          now: DateTime(2026, 11, 17, 9, 0), time: '08:00', days: '1,3,5');
      expect(r, DateTime(2026, 11, 16, 8, 0));
    });
  });
}