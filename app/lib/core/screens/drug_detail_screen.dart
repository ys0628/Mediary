import 'package:flutter/material.dart';
import '../../services/tts_service.dart';
import '../constants/app_assets.dart';
import '../models/drug.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// 약 상세 화면: 약 이름, 복용법(쉬운 설명 우선), 주의사항
class DrugDetailScreen extends StatefulWidget {
  final Drug drug;

  const DrugDetailScreen({
    super.key,
    required this.drug,
  });

  @override
  State<DrugDetailScreen> createState() => _DrugDetailScreenState();
}

class _DrugDetailScreenState extends State<DrugDetailScreen> {
  final _tts = TtsService();

  @override
  void dispose() {
    _tts.stop(); // 화면을 나가면 읽기 중단
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final drug = widget.drug;
    final cautions = drug.taboo.map((e) => e.toString()).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('상세정보'),
      ),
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

                              // 복용법: 쉬운 설명이 있으면 그것을, 없으면 원문을 보여 준다
                              _Section(
                                iconPath: AppAssets.icWater,
                                title: '복용법',
                                lines: [
                                  if (drug.hasEasyText)
                                    drug.easyText!
                                  else
                                    drug.useMethod ?? '복용법 정보가 없어요.',
                                ],
                                bigText: drug.hasEasyText,
                              ),

                              // 쉬운 설명이 있을 때만 읽어주기, AI 안내, 원문 표시
                              if (drug.hasEasyText) ...[
                                const SizedBox(height: 12),

                                OutlinedButton(
                                  // 테마의 큰 버튼 크기 대신 작게 덮어쓴다
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 52),
                                  ),
                                  onPressed: () {
                                    _tts.speak(drug.easyText!);
                                  },
                                  child: const Text('읽어주기'),
                                ),

                                const SizedBox(height: 12),

                                const Text(
                                  'AI가 원문을 쉽게 바꾼 설명이에요. 정확한 내용은 원문을 확인하세요.',
                                  style: AppTextStyles.navLabel,
                                ),

                                if (drug.useMethod != null) ...[
                                  const SizedBox(height: 12),

                                  Text(
                                    '원문: ${drug.useMethod}',
                                    style: AppTextStyles.captionLarge,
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
                    child: ElevatedButton.icon(
                      onPressed: () {
                        // TODO: 내 약에 추가하기 동작 연결
                      },
                      icon: Image.asset(
                        AppAssets.icAdd,
                        width: 24,
                        height: 24,
                        color: AppColors.onPrimary,
                      ),
                      label: const Text('내 약에 추가하기'),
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

/// 대체 아이콘 + 약 이름 (사진은 일단 인터넷에서 가져오지 않는다)
class _Header extends StatelessWidget {
  final Drug drug;

  const _Header({
    required this.drug,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            width: 100,
            height: 100,
            color: AppColors.imageBackground,
            alignment: Alignment.center,
            child: Image.asset(
              AppAssets.icPillFilled,
              width: 56,
              height: 56,
              color: AppColors.textSecondary,
            ),
          ),
        ),

        const SizedBox(width: 16),

        Expanded(
          child: Text(
            drug.name,
            style: AppTextStyles.drugTitle,
          ),
        ),
      ],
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
    final lineStyle = bigText
        ? AppTextStyles.drugTitle.copyWith(
            fontSize: 22,
            height: 1.5,
          )
        : AppTextStyles.captionLarge.copyWith(
            height: 1.5,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Image.asset(
              iconPath,
              width: 28,
              height: 28,
              color: AppColors.primary,
            ),

            const SizedBox(width: 10),

            Text(
              title,
              style: AppTextStyles.itemTitle.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '•  ',
                  style: lineStyle,
                ),

                Expanded(
                  child: Text(
                    line,
                    style: lineStyle,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}