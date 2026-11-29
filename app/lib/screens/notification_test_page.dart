import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../core/screens/notification_drug_list_screen.dart';
import '../core/theme/app_text_styles.dart';
import '../data/database/app_database.dart';
import '../data/models/medicine.dart';
import '../data/repositories/intake_log_repository.dart';
import '../data/repositories/medicine_repository.dart';
import '../dev/mock_medicine_seeder.dart';
import '../services/drug_api.dart';
import '../services/intake_actions.dart';
import '../services/medicine_import.dart';
import '../services/notification_service.dart';
import '../utils/notification_payload.dart';

/// 복약 알림 테스트 페이지 (flutter run -t lib/main_notification_test.dart)
/// 화면 모양은 dev_main.dart 테스트 페이지와 같은 양식(AppTheme, 여백 21, 버튼 간격 12)
class NotificationTestPage extends StatefulWidget {
  const NotificationTestPage({super.key});

  @override
  State<NotificationTestPage> createState() => _NotificationTestPageState();
}

class _NotificationTestPageState extends State<NotificationTestPage> {
  final _service = NotificationService.instance;
  final _api = DrugApi();
  // 서버 진단 스크립트(server/scripts)에서 쓰던 예시 바코드
  final _barcodes = TextEditingController(text: '8806439037301, 8800540009103');
  String _permission = '권한 상태 미확인';
  bool _loading = false;
  final List<String> _log = [];
  StreamSubscription<String?>? _tapSub;

  @override
  void initState() {
    super.initState();
    // 앱이 실행 중일 때 알림을 누르면 약 목록 화면으로
    _tapSub = _service.taps.listen(_openFromPayload);
    // 앱이 꺼져 있다가 알림으로 켜졌다면, 첫 화면이 그려진 뒤 약 목록 화면으로
    final launch = _service.launchPayload;
    if (launch != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openFromPayload(launch),
      );
    }
  }

  @override
  void dispose() {
    _tapSub?.cancel();
    _barcodes.dispose();
    super.dispose();
  }

  /// 알림 payload → 일정·약 확인 → '먹었어요' 약 목록 화면 열기
  Future<void> _openFromPayload(String? payload) async {
    final target = await resolveIntakeTarget(payload);
    if (!mounted) return;
    if (target == null) {
      _addLog('알림의 일정을 찾지 못함 (약을 먼저 불러오세요): ${_describe(payload)}');
      return;
    }
    _addLog('약 목록 화면 열기: 일정 ${target.scheduleId}, 약 ${target.medicineIds}');
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotificationDrugListScreen(target: target),
      ),
    );
  }

  void _addLog(String text) {
    if (!mounted) return;
    final now = TimeOfDay.now().format(context);
    setState(() => _log.insert(0, '[$now] $text'));
  }

  Future<void> _requestNotification() async {
    final granted = await _service.requestNotificationPermission();
    _addLog('알림 권한: ${granted ? "허용" : "거부"}');
    await _refreshPermission();
  }

  Future<void> _requestExact() async {
    await _service.requestExactAlarmPermission();
    _addLog('정확한 알람 설정 화면 열림 → 허용 후 돌아와서 "권한 상태 확인"');
  }

  Future<void> _refreshPermission() async {
    final exact = await _service.canScheduleExact();
    setState(() => _permission = '정확한 알람: ${exact ? "허용됨" : "꺼져 있음"}');
  }

  Future<void> _schedule(int id, String label, Duration delay) async {
    try {
      final when = await _service.scheduleAfter(
        id: id,
        delay: delay,
        title: '[테스트 $label] 복약 알림',
        payload: NotificationPayload(scheduleId: id).encode(),
      );
      if (!mounted) return;
      _addLog('알림 $label 예약 → ${TimeOfDay.fromDateTime(when).format(context)}');
    } catch (e) {
      if (!mounted) return;
      _addLog('알림 $label 예약 실패: $e');
    }
  }

  Future<void> _showPending() async {
    final list = await _service.pending();
    _addLog('예약된 알림 ${list.length}개: ${list.map((p) => p.id).join(", ")}');
  }

  Future<void> _cancelAll() async {
    await _service.cancelAll();
    _addLog('모든 알림 취소');
  }

  /// 입력한 바코드마다 서버에서 약 정보를 받아 DB에 저장하고 일정을 만든다
  Future<void> _loadFromServer() async {
    final codes = _barcodes.text
        .split(RegExp(r'[,\s]+'))
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();
    if (codes.isEmpty) {
      _addLog('바코드를 입력하세요');
      return;
    }

    setState(() => _loading = true);
    final meds = <Medicine>[];
    for (final code in codes) {
      _addLog('서버 조회 중: $code');
      try {
        final m = await importMedicineByBarcode(code, api: _api);
        meds.add(m);
        _addLog(
          '저장: ${m.name} (생김새 ${m.color ?? "-"}/${m.shape ?? "-"}/'
          '${m.printFront ?? "-"}, 사진 ${m.image == null ? "없음" : "있음"}, '
          '쉬운 설명 ${m.easyText == null ? "없음" : "있음"})',
        );
      } catch (e) {
        debugPrint('[약 불러오기] 실패 $code: $e');
        _addLog('조회 실패 $code: $e');
      }
    }
    if (mounted) setState(() => _loading = false);
    await _saveSchedules(meds);
  }

  /// 서버 없이 목업 약(assets/mock/drugs_mock.json)으로 일정 만들기
  Future<void> _loadFromMock() async {
    try {
      await _saveSchedules(await seedMockMedicines());
    } catch (e) {
      _addLog('목업 약 불러오기 실패: $e');
    }
  }

  /// 약마다 일정 하나씩 만든다 (일정 1 = 첫 번째 약, 일정 2 = 두 번째 약 …, 현재 시각, 매일)
  /// 테스트 일정(1~3)은 지우고 새로 만든다.
  Future<void> _saveSchedules(List<Medicine> meds) async {
    if (meds.isEmpty) {
      _addLog('저장된 약이 없어 일정을 만들지 않았어요');
      return;
    }
    try {
      final db = await AppDatabase.instance.database;
      final now = DateTime.now();
      final hhmm =
          '${now.hour.toString().padLeft(2, '0')}:'
          '${now.minute.toString().padLeft(2, '0')}';
      await db.delete('intake_schedule', where: 'id IN (1, 2, 3)');
      for (var i = 0; i < meds.length && i < 3; i++) {
        await db.insert('intake_schedule', {
          'id': i + 1,
          'medicine_id': meds[i].id,
          'time': hhmm,
          'days': '1,2,3,4,5,6,7',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        _addLog('일정 ${i + 1} 생성: ${meds[i].name}, $hhmm');
      }
    } catch (e) {
      _addLog('일정 만들기 실패: $e');
    }
  }

  // 오늘 복용 기록 보기
  Future<void> _showTodayLogs() async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final logs = await IntakeLogRepository().getByDate(today);
    _addLog(
      '오늘 기록 ${logs.length}개: '
      '${logs.map((l) => l.toMap()).toList()}',
    );
  }

  // payload로 어떤 약들이 나오는지 확인
  Future<void> _resolveTest() async {
    final payload = const NotificationPayload(scheduleId: 1).encode();
    final target = await resolveIntakeTarget(payload);
    if (target == null) {
      _addLog('대상 없음 (약을 먼저 불러오세요)');
      return;
    }
    final meds = await MedicineRepository().getByIds(target.medicineIds);
    _addLog(
      '일정 ${target.scheduleId} → 예정 ${target.scheduledAt}, '
      '약: ${meds.map((m) => m.name).toList()}',
    );
  }

  String _describe(String? raw) {
    if (raw == null) return '없음';
    final p = NotificationPayload.decode(raw);
    return p == null ? '알 수 없는 형식 ($raw)' : '일정 ID ${p.scheduleId}';
  }

  // 테스트 페이지는 버튼·글자가 많아서 앱 화면보다 작게 쓴다 (색·모서리 등은 AppTheme 그대로)
  static const double _buttonHeight = 44; // 앱 테마 67 → 테마 적용 전 기본 크기(40) 정도
  static final _titleStyle = AppTextStyles.pageTitle.copyWith(fontSize: 20);
  static final _bodyStyle = AppTextStyles.body.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w500,
  );
  static final _captionStyle = AppTextStyles.caption.copyWith(fontSize: 14);
  static final _logStyle = AppTextStyles.caption.copyWith(fontSize: 13);

  /// 앱 테마에서 버튼 높이·글자 크기만 줄인 테마
  ThemeData _compactTheme(ThemeData base) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    final textStyle = AppTextStyles.button.copyWith(fontSize: 15);
    const size = Size(double.infinity, _buttonHeight);
    return base.copyWith(
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: base.elevatedButtonTheme.style?.copyWith(
          minimumSize: const WidgetStatePropertyAll(size),
          textStyle: WidgetStatePropertyAll(textStyle),
          shape: WidgetStatePropertyAll(shape),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: base.outlinedButtonTheme.style?.copyWith(
          minimumSize: const WidgetStatePropertyAll(size),
          textStyle: WidgetStatePropertyAll(textStyle),
          shape: WidgetStatePropertyAll(shape),
        ),
      ),
    );
  }

  // 구역 제목
  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(title, style: _titleStyle),
  );

  // 버튼 사이 간격
  List<Widget> _spaced(List<Widget> buttons) => [
    for (var i = 0; i < buttons.length; i++) ...[
      if (i > 0) const SizedBox(height: 8),
      buttons[i],
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final caption = _captionStyle;

    return Theme(
      data: _compactTheme(Theme.of(context)),
      child: Scaffold(
        appBar: AppBar(title: const Text('복약 알림 테스트')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(21, 8, 21, 32),
            children: [
              Text(
                '앱 실행 원인 알림: ${_describe(_service.launchPayload)}',
                style: caption,
              ),
              ValueListenableBuilder<String?>(
                valueListenable: _service.tappedPayload,
                builder: (_, value, _) =>
                    Text('실행 중 탭한 알림: ${_describe(value)}', style: caption),
              ),

              _section('1. 권한'),
              Text(_permission, style: _bodyStyle),
              const SizedBox(height: 12),
              ..._spaced([
                ElevatedButton(
                  onPressed: _requestNotification,
                  child: const Text('알림 권한 요청'),
                ),
                ElevatedButton(
                  onPressed: _requestExact,
                  child: const Text('정확한 알람 권한 설정'),
                ),
                OutlinedButton(
                  onPressed: _refreshPermission,
                  child: const Text('권한 상태 확인'),
                ),
              ]),

              _section('2. 약 불러오기'),
              Text('서버: ${_api.baseUrl}', style: caption),
              const SizedBox(height: 8),
              TextField(
                controller: _barcodes,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: '바코드 (여러 개는 쉼표로 구분, 최대 3개)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              ..._spaced([
                ElevatedButton(
                  onPressed: _loading ? null : _loadFromServer,
                  child: Text(_loading ? '불러오는 중…' : '바코드로 약 불러와 일정 만들기'),
                ),
                OutlinedButton(
                  onPressed: _loading ? null : _loadFromMock,
                  child: const Text('목업 약으로 일정 만들기 (서버 없이)'),
                ),
              ]),

              _section('3. 알림'),
              ..._spaced([
                ElevatedButton(
                  onPressed: () =>
                      _schedule(1, 'A', const Duration(seconds: 10)),
                  child: const Text('알림 A: 10초 뒤 (일정 1)'),
                ),
                ElevatedButton(
                  onPressed: () =>
                      _schedule(2, 'B', const Duration(seconds: 10)),
                  child: const Text('알림 B: 10초 뒤 (일정 2)'),
                ),
                ElevatedButton(
                  onPressed: () =>
                      _schedule(3, 'C', const Duration(minutes: 5)),
                  child: const Text('알림 C: 5분 뒤 (일정 3, 재부팅 테스트)'),
                ),
                OutlinedButton(
                  onPressed: _showPending,
                  child: const Text('예약 목록 확인'),
                ),
                OutlinedButton(
                  onPressed: _cancelAll,
                  child: const Text('모든 알림 취소'),
                ),
              ]),

              _section('4. 확인'),
              ..._spaced([
                OutlinedButton(
                  onPressed: () => _openFromPayload(
                    const NotificationPayload(scheduleId: 1).encode(),
                  ),
                  child: const Text('알림 없이 약 목록 화면 열기 (일정 1)'),
                ),
                OutlinedButton(
                  onPressed: _showTodayLogs,
                  child: const Text('오늘 복용 기록 보기'),
                ),
                OutlinedButton(
                  onPressed: _resolveTest,
                  child: const Text('payload로 약 조회'),
                ),
              ]),

              _section('기록'),
              for (final l in _log) Text(l, style: _logStyle),
            ],
          ),
        ),
      ),
    );
  }
}
