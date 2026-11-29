import 'package:flutter/material.dart';

import '../../data/models/medicine.dart';
import '../../data/repositories/medicine_repository.dart';
import '../../services/tts_service.dart';
import '../constants/app_assets.dart';
import '../models/drug.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// 약 상세 화면: 약 이름, 복용법(쉬운 설명 우선), 주의사항
class DrugDetailScreen extends StatefulWidget {
  final Drug drug;

  const DrugDetailScreen({super.key, required this.drug});

  @override
  State<DrugDetailScreen> createState() => _DrugDetailScreenState();
}

class _DrugDetailScreenState extends State<DrugDetailScreen> {
  final _tts = TtsService();
  final _medicines = MedicineRepository();
  bool _showOriginal = false; // '원문 보기'를 눌렀는지
  bool _inMyMeds = false; //     이미 내 약에 있는지 (있으면 추가 버튼 대신 안내)
  bool _adding = false; //       저장 중 (중복 클릭 방지)

  @override
  void initState() {
    super.initState();
    _checkInMyMeds();
  }

  @override
  void dispose() {
    _tts.stop(); // 화면을 나가면 읽기 중단
    super.dispose();
  }

  // 같은 약(품목기준코드)이 이미 내 약에 있는지 확인
  Future<void> _checkInMyMeds() async {
    try {
      final existing = await _medicines.getByItemSeq(widget.drug.id);
      if (mounted && existing != null) setState(() => _inMyMeds = true);
    } catch (e) {
      debugPrint('[약 상세] 내 약 확인 실패: $e');
    }
  }

  // 내 약에 추가: 이 화면의 약 정보를 그대로 medicine 테이블에 저장한다
  Future<void> _addToMyMeds() async {
    if (_adding || _inMyMeds) return;
    setState(() => _adding = true);
    final drug = widget.drug;
    try {
      // 그 사이에 다른 화면에서 추가됐을 수도 있어 한 번 더 확인
      if (await _medicines.getByItemSeq(drug.id) == null) {
        await _medicines.insert(
          Medicine(
            itemSeq: drug.id,
            name: drug.name,
            image: drug.imageUrl,
            shape: drug.shape,
            color: drug.color,
            printFront: drug.printFront,
            useMethod: drug.useMethod,
            easyText: drug.easyText,
          ),
        );
      }
      if (!mounted) return;
      setState(() => _inMyMeds = true);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('내 약에 추가했어요.')));
    } catch (e) {
      debugPrint('[약 상세] 내 약 추가 실패: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('추가하지 못했어요. 다시 눌러 주세요.')));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  // 테마의 큰 버튼(높이 67) 대신 작게
  static final _smallButton = OutlinedButton.styleFrom(
    minimumSize: const Size(0, 44),
    textStyle: AppTextStyles.button.copyWith(fontSize: 16),
  );

  @override
  Widget build(BuildContext context) {
    final drug = widget.drug;
    final cautions = drug.taboo.map((e) => e.toString()).toList();
    final guide = drug.hasEasyText ? _EasyGuide.parse(drug.easyText!) : null;

    return Scaffold(
      appBar: AppBar(title: const Text('상세정보')),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              // 상단 여백
              const SizedBox(height: 35),

              // 약 상세정보 카드
              // 디자인 크기(368 x 586)는 기본값으로 두고,
              // 내용이 길어지면 카드가 세로로 늘어나게 한다.
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 17),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 368,
                      minHeight: 586,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 약 이미지 및 이름
                              _Header(drug: drug),

                              const SizedBox(height: 28),

                              // 복용법: 쉬운 설명이 있으면 효능·복용법만 펼쳐 보여 주고, 없으면 원문을 보여 준다
                              _Section(
                                iconPath: AppAssets.icWater,
                                title: '복용법',
                                lines: guide != null
                                    ? guide.mainLines
                                    : [drug.useMethod ?? '복용법 정보가 없어요.'],
                                bigText: guide != null,
                              ),

                              // 쉬운 설명이 있을 때만 읽어주기, AI 안내, 원문 보기, 접힌 항목
                              if (guide != null) ...[
                                const SizedBox(height: 16),

                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        style: _smallButton,
                                        // 효능·복용법만 읽는다 (경고·주의사항 등 접힌 항목은 읽지 않음)
                                        onPressed: () {
                                          _tts.speak(guide.speakText);
                                        },
                                        child: const Text('읽어주기'),
                                      ),
                                    ),
                                    if (drug.useMethod != null) ...[
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton(
                                          style: _smallButton,
                                          onPressed: () => setState(
                                            () =>
                                                _showOriginal = !_showOriginal,
                                          ),
                                          child: Text(
                                            _showOriginal ? '원문 닫기' : '원문 보기',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),

                                const SizedBox(height: 12),

                                Text(
                                  'AI가 원문을 쉽게 바꾼 설명이에요. 정확한 내용은 원문을 확인하세요.',
                                  style: AppTextStyles.caption.copyWith(
                                    fontSize: 13,
                                  ),
                                ),

                                // 원문 보기를 눌렀을 때만 (지금은 복용법 원문만 저장되어 있다)
                                if (_showOriginal &&
                                    drug.useMethod != null) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '복용법 원문',
                                          style: AppTextStyles.itemTitle
                                              .copyWith(fontSize: 14),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          drug.useMethod!,
                                          style: AppTextStyles.caption.copyWith(
                                            fontSize: 14,
                                            height: 1.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],

                                // 경고·주의사항·상호작용·부작용: 제목만 보이고 누르면 펼쳐진다
                                if (guide.moreSections.isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  for (final section in guide.moreSections)
                                    _FoldedSection(
                                      title: section.title,
                                      lines: section.lines,
                                    ),
                                ],
                              ],

                              // 주의사항: 데이터가 있을 때만
                              if (cautions.isNotEmpty) ...[
                                const SizedBox(height: 28),

                                _Section(
                                  iconPath: AppAssets.icCaution,
                                  title: '주의사항',
                                  lines: cautions,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 카드와 하단 버튼 사이 간격
              const SizedBox(height: 54),

              // 내 약에 추가하기 버튼
              // 높이 67, 모서리, 색은 app_theme 의 elevatedButtonTheme 이 정한다.
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 17),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 343),
                    // 이미 내 약에 있으면 눌리지 않는 버튼으로 안내만 한다
                    child: ElevatedButton.icon(
                      onPressed: (_inMyMeds || _adding) ? null : _addToMyMeds,
                      icon: Image.asset(
                        _inMyMeds ? AppAssets.icCheck : AppAssets.icAdd,
                        width: 24,
                        height: 24,
                        color: _inMyMeds
                            ? AppColors.textSecondary
                            : AppColors.onPrimary,
                      ),
                      label: Text(_inMyMeds ? '내 약에 있는 약이에요' : '내 약에 추가하기'),
                    ),
                  ),
                ),
              ),

              // 화면 하단 여백
              const SizedBox(height: 52),
            ],
          ),
        ),
      ),
    );
  }
}

/// 약 사진(정사각형 칸) + 약 이름. 사진이 없거나 불러오지 못하면 대체 아이콘
class _Header extends StatelessWidget {
  final Drug drug;

  const _Header({required this.drug});

  @override
  Widget build(BuildContext context) {
    final url = drug.imageUrl;
    final hasImage = url != null && url.trim().isNotEmpty;

    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            width: 80,
            height: 80,
            color: AppColors.imageBackground,
            alignment: Alignment.center,
            // 낱알 사진은 가로로 긴 사진이라, 가운데를 기준으로 잘라 칸을 꽉 채운다(cover)
            child: hasImage
                ? Image.network(
                    url,
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    loadingBuilder: (_, child, progress) =>
                        progress == null ? child : const _PillIcon(),
                    errorBuilder: (_, error, _) {
                      debugPrint('[약 상세] 사진 불러오기 실패: $url ($error)');
                      return const _PillIcon();
                    },
                  )
                : const _PillIcon(),
          ),
        ),

        const SizedBox(width: 16),

        Expanded(
          child: Text(
            drug.name,
            style: AppTextStyles.drugTitle.copyWith(fontSize: 20),
          ),
        ),
      ],
    );
  }
}

/// 사진 대신 쓰는 알약 아이콘
class _PillIcon extends StatelessWidget {
  const _PillIcon();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      AppAssets.icPillFilled,
      width: 44,
      height: 44,
      color: AppColors.textSecondary,
    );
  }
}

/// 아이콘 + 제목 + 불릿 목록 (복용법, 주의사항 공통)
class _Section extends StatelessWidget {
  final String iconPath;
  final String title;
  final List<String> lines;
  final bool bigText; // 쉬운 설명처럼 더 크고 진하게 보여 줄 때

  const _Section({
    required this.iconPath,
    required this.title,
    required this.lines,
    this.bigText = false,
  });

  @override
  Widget build(BuildContext context) {
    // 쉬운 설명은 원문보다 조금 크고 진하게 (예전 22 / 18 → 17 / 15)
    final lineStyle = bigText
        ? AppTextStyles.drugTitle.copyWith(fontSize: 17, height: 1.5)
        : AppTextStyles.captionLarge.copyWith(fontSize: 15, height: 1.5);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Image.asset(
              iconPath,
              width: 24,
              height: 24,
              color: AppColors.primary,
            ),

            const SizedBox(width: 10),

            Text(
              title,
              style: AppTextStyles.itemTitle.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        _BulletLines(lines: lines, style: lineStyle),
      ],
    );
  }
}

/// 불릿 목록. "- 이런 분은…" 처럼 이미 '-' 로 시작하는 줄은 한 칸 들여 쓴 하위 항목으로 보여 준다
class _BulletLines extends StatelessWidget {
  final List<String> lines;
  final TextStyle style;

  const _BulletLines({required this.lines, required this.style});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in lines)
          Padding(
            padding: EdgeInsets.only(
              bottom: 6,
              left: line.startsWith('- ') ? 16 : 0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.startsWith('- ') ? '-  ' : '•  ', style: style),
                Expanded(
                  child: Text(
                    line.startsWith('- ') ? line.substring(2) : line,
                    style: style,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 접힌 항목 (경고·주의사항·상호작용·부작용). 제목을 누르면 펼쳐진다
class _FoldedSection extends StatelessWidget {
  final String title;
  final List<String> lines;

  const _FoldedSection({required this.title, required this.lines});

  @override
  Widget build(BuildContext context) {
    return Theme(
      // ExpansionTile 의 위아래 구분선 없애기
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        iconColor: AppColors.primary,
        collapsedIconColor: AppColors.textSecondary,
        title: Text(
          title,
          style: AppTextStyles.itemTitle.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        children: [
          _BulletLines(
            lines: lines,
            style: AppTextStyles.captionLarge.copyWith(
              fontSize: 15,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// 쉬운 설명(서버 easyGuide.js 가 만든 글)을 항목별로 나눈 것
///
/// 서버는 "효능: …", "복용법: …", "경고: …", "주의사항:"(다음 줄부터 "- 묶음: 내용"),
/// "상호작용: …", "부작용: …" 형식으로 보낸다. 화면에서는
///   - 효능·복용법 → 펼쳐서 보여 주고 읽어 준다 (mainLines, speakText)
///   - 나머지 → 접어서 보여 준다 (moreSections)
/// 형식이 맞지 않는 글(예: 목업의 한 줄 설명)은 전체를 펼쳐 보여 주고 전체를 읽는다.
class _EasyGuide {
  final List<String> mainLines;
  final List<({String title, List<String> lines})> moreSections;
  final String speakText;

  const _EasyGuide({
    required this.mainLines,
    required this.moreSections,
    required this.speakText,
  });

  static const _mainLabels = {'효능', '복용법'};
  static final _labelLine = RegExp(r'^(효능|복용법|경고|주의사항|상호작용|부작용)\s*:\s*(.*)$');

  factory _EasyGuide.parse(String text) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final preamble = <String>[]; // 첫 항목 이전 줄
    final sections = <({String title, List<String> lines})>[];
    for (final line in lines) {
      final m = _labelLine.firstMatch(line);
      if (m != null) {
        final rest = m.group(2)!.trim();
        sections.add((title: m.group(1)!, lines: [if (rest.isNotEmpty) rest]));
      } else if (sections.isEmpty) {
        preamble.add(line);
      } else {
        sections.last.lines.add(line);
      }
    }

    // 항목 형식이 아니면 전체를 그대로
    if (sections.isEmpty) {
      return _EasyGuide(
        mainLines: lines,
        moreSections: const [],
        speakText: text,
      );
    }

    final main = [
      ...preamble,
      for (final sec in sections)
        if (_mainLabels.contains(sec.title))
          for (var i = 0; i < sec.lines.length; i++)
            i == 0 ? '${sec.title}: ${sec.lines[i]}' : sec.lines[i],
    ];
    final more = [
      for (final sec in sections)
        if (!_mainLabels.contains(sec.title) && sec.lines.isNotEmpty) sec,
    ];
    // 읽어 줄 글: 화면과 같은 내용이되 "효능:", "복용법:" 같은 항목 이름은 빼고 내용만
    // (예: "이 약은 감기의 … 사용해요. 만 15세 이상 및 성인은 …")
    final speak = [
      ...preamble,
      for (final sec in sections)
        if (_mainLabels.contains(sec.title)) ...sec.lines,
    ];

    return _EasyGuide(
      // 효능·복용법이 하나도 없으면 접힌 항목만 남지 않도록 안내 한 줄
      mainLines: main.isEmpty ? ['아래 항목을 눌러 확인하세요.'] : main,
      moreSections: more,
      speakText: speak.join('\n'),
    );
  }
}
