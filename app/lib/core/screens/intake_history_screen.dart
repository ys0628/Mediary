import 'package:flutter/material.dart';

import '../../data/repositories/intake_log_repository.dart';
import '../../data/repositories/medicine_repository.dart';
import '../../data/models/intake_log.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// 복용 기록 화면에 표시할 데이터
class _HistoryItem {
  final IntakeLog log;
  final String medicineName;

  const _HistoryItem({
    required this.log,
    required this.medicineName,
  });
}

/// 오늘의 복용 기록 확인 화면
class IntakeHistoryScreen extends StatefulWidget {
  const IntakeHistoryScreen({super.key});

  @override
  State<IntakeHistoryScreen> createState() =>
      _IntakeHistoryScreenState();
}

class _IntakeHistoryScreenState extends State<IntakeHistoryScreen> {
  late final Future<List<_HistoryItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _loadHistory();
  }

  /// 오늘 날짜의 복용 기록과 약 이름 불러오기
  Future<List<_HistoryItem>> _loadHistory() async {
    final now = DateTime.now();

    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';

    // 오늘 날짜의 복용 기록 조회
    final logs = await IntakeLogRepository().getByDate(today);

    if (logs.isEmpty) return [];

    // 기록에 있는 약 ID 목록 추출
    final ids = logs.map((log) => log.medicineId).toSet().toList();

    // 약 정보 조회
    final medicines = await MedicineRepository().getByIds(ids);

    final medicineMap = {
      for (final medicine in medicines)
        if (medicine.id != null) medicine.id!: medicine.name,
    };

    // 복용 기록 + 약 이름 결합
    return [
      for (final log in logs)
        _HistoryItem(
          log: log,
          medicineName:
              medicineMap[log.medicineId] ?? '알 수 없는 약',
        ),
    ];
  }

  /// 시간 표시 (예: 오전 8:00)
  String _timeLabel(String dateTime) {
    final time = DateTime.parse(dateTime);

    final period = time.hour < 12 ? '오전' : '오후';
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');

    return '$period $hour:$minute';
  }

  /// 복용 상태 표시
  String _statusLabel(String status) {
    switch (status) {
      case 'taken':
        return '복용 완료';
      case 'missed':
        return '미복용';
      case 'skipped':
        return '건너뜀';
      default:
        return '확인 필요';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'taken':
        return AppColors.statusDone;
      case 'missed':
        return const Color(0xFFE57373);
      case 'skipped':
        return AppColors.textSecondary;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('복용 기록'),
      ),
      body: SafeArea(
        child: FutureBuilder<List<_HistoryItem>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            if (snapshot.hasError) {
              debugPrint('[복용 기록] 조회 실패: ${snapshot.error}');
              return const Center(
                child: Text('복용 기록을 불러오지 못했어요.'),
              );
            }

            final items = snapshot.data ?? [];

            return ListView(
              padding: const EdgeInsets.fromLTRB(21, 16, 21, 24),
              children: [
                Text(
                  '${now.month}월 ${now.day}일 복용 기록',
                  style: AppTextStyles.pageTitle,
                ),
                const SizedBox(height: 20),

                if (items.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Column(
                        children: [
                          Icon(
                            Icons.medication_outlined,
                            size: 52,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 16),
                          Text(
                            '오늘 복용 기록이 없어요.',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  for (final item in items) ...[
                    _HistoryCard(
                      name: item.medicineName,
                      time: _timeLabel(item.log.scheduledAt),
                      status: _statusLabel(item.log.status),
                      statusColor: _statusColor(item.log.status),
                    ),
                    const SizedBox(height: 12),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 복용 기록 카드
class _HistoryCard extends StatelessWidget {
  final String name;
  final String time;
  final String status;
  final Color statusColor;

  const _HistoryCard({
    required this.name,
    required this.time,
    required this.status,
    required this.statusColor,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: AppColors.imageBackground,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.medication,
                color: AppColors.primary,
                size: 28,
              ),
            ),
            const SizedBox(width: 14),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppTextStyles.itemTitle,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    time,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),

            Text(
              status,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: statusColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}