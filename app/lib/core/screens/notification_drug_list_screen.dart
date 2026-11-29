import 'package:flutter/material.dart';

import '../../data/repositories/intake_log_repository.dart';
import '../../data/repositories/medicine_repository.dart';
import '../../services/intake_actions.dart';
import '../constants/app_assets.dart';
import '../models/drug.dart';
import 'drug_detail_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// 목록 한 줄에 필요한 정보만 담은 화면용 데이터
/// (DB 모델이 바뀌어도 화면은 이것만 알면 된다)
class NotificationDrugItem {
  final int id;
  final String name;
  final String? imageUrl; //  낱알 사진 (없으면 대체 아이콘)
  final String? shape; //     모양 (예: 원형)
  final String? color; //     색 (예: 하양)
  final String? printFront; // 앞면 각인 (예: AB)

  /// 카드를 누르면 여는 약 상세 화면의 데이터 (null 이면 상세 화면으로 가지 않음)
  final Drug? detail;

  const NotificationDrugItem({
    required this.id,
    required this.name,
    this.imageUrl,
    this.shape,
    this.color,
    this.printFront,
    this.detail,
  });

  /// "하양 · 원형 · 각인 AB" 처럼 생김새 한 줄. 정보가 하나도 없으면 null
  String? get appearanceText {
    String? clean(String? v) =>
        (v == null || v.trim().isEmpty) ? null : v.trim();
    final print = clean(printFront);
    final parts = [
      clean(color),
      clean(shape),
      if (print != null) '각인 $print',
    ].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

/// 알림을 눌렀을 때 뜨는 약 목록 화면
class NotificationDrugListScreen extends StatefulWidget {
  final IntakeTarget target;

  /// 테스트용: 넘기지 않으면 실제 DB 저장소를 쓴다
  final Future<List<NotificationDrugItem>> Function(List<int> ids)? loadItems;
  final Future<void> Function(int medicineId, DateTime scheduledAt)? markTaken;

  const NotificationDrugListScreen({
    super.key,
    required this.target,
    this.loadItems,
    this.markTaken,
  });

  @override
  State<NotificationDrugListScreen> createState() =>
      _NotificationDrugListScreenState();
}

class _NotificationDrugListScreenState
    extends State<NotificationDrugListScreen> {
  late final Future<List<NotificationDrugItem>> _future;
  final Set<int> _taken = {}; // 먹었어요 처리된 약 id
  final Set<int> _saving = {}; // 저장 중인 약 id (중복 클릭 방지)

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  // 약 정보 불러오기: 실제 DB 저장소 -> 화면용 데이터로 변환
  Future<List<NotificationDrugItem>> _load() async {
    final ids = widget.target.medicineIds;
    final loader = widget.loadItems;
    if (loader != null) return loader(ids);

    final medicines = await MedicineRepository().getByIds(ids);
    return [
      for (final m in medicines)
        if (m.id != null) // id가 없는 약은 목록에서 뺀다
          NotificationDrugItem(
            id: m.id!,
            name: m.name,
            imageUrl: m.image,
            shape: m.shape,
            color: m.color,
            printFront: m.printFront,
            detail: Drug.fromMedicine(m),
          ),
    ];
  }

  // '먹었어요' 저장
  Future<void> _save(int id) async {
    final at = widget.target.scheduledAt;
    final saver = widget.markTaken;
    if (saver != null) {
      await saver(id, at);
      return;
    }
    await IntakeLogRepository().markTaken(medicineId: id, scheduledAt: at);
  }

  Future<void> _markTaken(int id) async {
    if (_saving.contains(id) || _taken.contains(id)) return;
    setState(() => _saving.add(id));
    try {
      await _save(id);
      if (!mounted) return;
      setState(() => _taken.add(id));
    } catch (e) {
      debugPrint('[약 목록] 먹었어요 저장 실패: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('기록하지 못했어요. 다시 눌러 주세요.')));
    } finally {
      if (mounted) setState(() => _saving.remove(id));
    }
  }

  // 예: 오전 8:00
  String _timeLabel(DateTime t) {
    final period = t.hour < 12 ? '오전' : '오후';
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    return '$period $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('약 먹을 시간이에요')),
      body: SafeArea(
        child: FutureBuilder<List<NotificationDrugItem>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              debugPrint('[약 목록] 불러오기 실패: ${snapshot.error}');
              return const Center(child: Text('약 정보를 불러오지 못했어요.'));
            }
            final items = snapshot.data ?? [];
            if (items.isEmpty) {
              return const Center(child: Text('약 정보를 찾지 못했어요.'));
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(21, 8, 21, 24),
              children: [
                Text(
                  '${_timeLabel(widget.target.scheduledAt)} 복용할 약',
                  style: AppTextStyles.pageTitle,
                ),
                const SizedBox(height: 16),
                for (final item in items) ...[
                  _MedicineCard(
                    item: item,
                    taken: _taken.contains(item.id),
                    saving: _saving.contains(item.id),
                    onTaken: () => _markTaken(item.id),
                    onOpenDetail: item.detail == null
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  DrugDetailScreen(drug: item.detail!),
                            ),
                          ),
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

/// 약 카드: 낱알 사진(없으면 대체 아이콘) + 이름 + 생김새 + 먹었어요 버튼
/// 사진·이름 부분을 누르면 약 상세 화면(쉬운 설명, 읽어 주기)으로 간다
class _MedicineCard extends StatelessWidget {
  final NotificationDrugItem item;
  final bool taken;
  final bool saving;
  final VoidCallback onTaken;
  final VoidCallback? onOpenDetail;

  const _MedicineCard({
    required this.item,
    required this.taken,
    required this.saving,
    required this.onTaken,
    this.onOpenDetail,
  });

  @override
  Widget build(BuildContext context) {
    final url = item.imageUrl;
    final hasImage = url != null && url.trim().isNotEmpty;
    final appearance = item.appearanceText;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onOpenDetail,
              borderRadius: BorderRadius.circular(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 낱알 사진: 어떤 약을 먹을지 눈으로 확인하도록 크게 보여 준다
                  if (hasImage) ...[
                    _PillPhoto(url: url),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: [
                      if (!hasImage) ...[
                        const _PillIcon(),
                        const SizedBox(width: 16),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.name, style: AppTextStyles.itemTitle),
                            if (appearance != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                appearance,
                                style: AppTextStyles.body.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      // 누르면 상세 화면으로 간다는 표시
                      if (onOpenDetail != null)
                        Image.asset(
                          AppAssets.icChevronRight,
                          width: 24,
                          height: 24,
                          color: AppColors.textSecondary,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (taken)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    AppAssets.icCheck,
                    width: 24,
                    height: 24,
                    color: AppColors.statusDone,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '복용 완료',
                    style: AppTextStyles.itemTitle.copyWith(
                      color: AppColors.statusDone,
                    ),
                  ),
                ],
              )
            else
              ElevatedButton(
                // 테마의 높이 67 대신 조금 작게 덮어쓴다
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 52),
                ),
                onPressed: saving ? null : onTaken,
                child: const Text('먹었어요'),
              ),
          ],
        ),
      ),
    );
  }
}

/// 사진이 없을 때 쓰는 대체 아이콘
class _PillIcon extends StatelessWidget {
  const _PillIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: const BoxDecoration(
        color: AppColors.imageBackground,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Image.asset(
        AppAssets.icPillFilled,
        width: 36,
        height: 36,
        color: AppColors.textSecondary,
      ),
    );
  }
}

/// 낱알 사진. 불러오는 중·실패(오프라인 등)에는 대체 아이콘을 보여 준다
class _PillPhoto extends StatelessWidget {
  final String url;
  const _PillPhoto({required this.url});

  @override
  Widget build(BuildContext context) {
    const placeholder = Center(child: _PillIcon());
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 140,
        width: double.infinity,
        color: AppColors.imageBackground,
        child: Image.network(
          url,
          fit: BoxFit.contain,
          loadingBuilder: (_, child, progress) =>
              progress == null ? child : placeholder,
          errorBuilder: (_, error, _) {
            debugPrint('[약 목록] 사진 불러오기 실패: $url ($error)');
            return placeholder;
          },
        ),
      ),
    );
  }
}
