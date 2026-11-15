import 'package:flutter_test/flutter_test.dart';
import 'package:mediary/data/models/intake_schedule.dart';
import 'package:mediary/utils/notification_id.dart';

void main() {
  group('make / parse', () {
    test('매일 일정은 끝자리 0', () {
      expect(NotificationId.make(scheduleId: 12), 120);
    });

    test('요일 일정은 끝자리가 요일 번호', () {
      expect(NotificationId.make(scheduleId: 15, weekday: 3), 153);
    });

    test('만들고 풀면 원래 값으로 돌아옴', () {
      final id = NotificationId.make(scheduleId: 15, weekday: 5);
      final r = NotificationId.parse(id);
      expect(r.scheduleId, 15);
      expect(r.weekday, 5);
    });

    test('서로 다른 일정·요일은 번호가 겹치지 않음', () {
      final ids = <int>{};
      for (var s = 1; s <= 50; s++) {
        ids.addAll(NotificationId.allFor(s));
      }
      expect(ids.length, 50 * 8);
    });
  });

  group('잘못된 값 거부', () {
    test('요일 칸이 8 이상이면 오류', () {
      expect(() => NotificationId.make(scheduleId: 1, weekday: 8),
          throwsArgumentError);
    });

    test('일정 ID가 0이면 오류', () {
      expect(() => NotificationId.make(scheduleId: 0), throwsArgumentError);
    });

    test('최대 일정 ID도 Android 번호 한도 안에 들어감', () {
      final id = NotificationId.make(
          scheduleId: NotificationId.maxScheduleId, weekday: 7);
      expect(id <= 2147483647, isTrue);
    });
  });

  group('weekdaysToSchedule', () {
    test('7일 전부면 매일(0) 하나로', () {
      expect(NotificationId.weekdaysToSchedule('1,2,3,4,5,6,7'), [0]);
    });

    test('일부 요일은 정렬된 목록으로', () {
      expect(NotificationId.weekdaysToSchedule('5, 1,3'), [1, 3, 5]);
    });

    test('빈 값이면 오류', () {
      expect(() => NotificationId.weekdaysToSchedule(''), throwsArgumentError);
    });
  });

  group('idsForSchedule', () {
    test('매일 일정은 번호 하나', () {
      final s = IntakeSchedule(
          id: 12, medicineId: 1, time: '08:00', days: '1,2,3,4,5,6,7');
      expect(NotificationId.idsForSchedule(s), [120]);
    });

    test('요일 일정은 요일마다 번호', () {
      final s =
          IntakeSchedule(id: 15, medicineId: 1, time: '20:00', days: '1,3,5');
      expect(NotificationId.idsForSchedule(s), [151, 153, 155]);
    });

    test('저장 전 일정(id 없음)은 오류', () {
      final s = IntakeSchedule(medicineId: 1, time: '08:00', days: '1');
      expect(() => NotificationId.idsForSchedule(s), throwsArgumentError);
    });
  });

  group('parseTime', () {
    test('08:00 → 8시 0분', () {
      final t = NotificationId.parseTime('08:00');
      expect(t.hour, 8);
      expect(t.minute, 0);
    });

    test('잘못된 시간은 오류', () {
      expect(() => NotificationId.parseTime('25:00'), throwsArgumentError);
      expect(() => NotificationId.parseTime('8시'), throwsArgumentError);
    });
  });
}