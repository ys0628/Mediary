import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediary/core/models/drug.dart';
import 'package:mediary/core/screens/drug_detail_screen.dart';

// 서버(easyGuide.js)가 만드는 쉬운 설명 형식 (실제 응답을 줄인 것)
const _easyText = '''효능: 이 약은 감기의 여러 증상의 완화에 사용해요.
복용법: 만 15세 이상 및 성인은 1회 2캡슐씩, 1일 3회 식후 30분에 복용합니다.
경고: 매일 세잔 이상 술을 마시는 사람은 의사 또는 약사와 상의하세요.
주의사항:
- 이런 분은 복용하지 마세요: 만 3개월 미만의 아기
- 복용 중 주의할 점: 장기간 계속하여 복용하지 마세요.
상호작용: MAO억제제
부작용: 발진, 가려움 등의 증상이 나타날 수 있어요. 이럴 땐 그만 드시고 상담하세요.''';

Widget _app(Drug drug) => MaterialApp(home: DrugDetailScreen(drug: drug));

void main() {
  testWidgets('효능·복용법은 펼쳐 보이고, 나머지는 제목만 보이다가 누르면 펼쳐진다', (tester) async {
    await tester.pumpWidget(
      _app(
        const Drug(
          id: '201802695',
          name: '테스트캡슐',
          useMethod: '원문 복용법',
          easyText: _easyText,
        ),
      ),
    );

    // 펼쳐진 부분
    expect(find.text('효능: 이 약은 감기의 여러 증상의 완화에 사용해요.'), findsOneWidget);
    expect(
      find.text('복용법: 만 15세 이상 및 성인은 1회 2캡슐씩, 1일 3회 식후 30분에 복용합니다.'),
      findsOneWidget,
    );

    // 접힌 부분: 제목만 있고 내용은 안 보인다
    for (final title in ['경고', '주의사항', '상호작용', '부작용']) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('MAO억제제'), findsNothing);

    // 누르면 펼쳐진다 ("- " 하위 항목은 '-' 를 떼고 표시)
    await tester.ensureVisible(find.text('주의사항'));
    await tester.tap(find.text('주의사항'));
    await tester.pumpAndSettle();
    expect(find.text('이런 분은 복용하지 마세요: 만 3개월 미만의 아기'), findsOneWidget);

    await tester.ensureVisible(find.text('상호작용'));
    await tester.tap(find.text('상호작용'));
    await tester.pumpAndSettle();
    expect(find.text('MAO억제제'), findsOneWidget);
  });

  testWidgets('항목 형식이 아닌 쉬운 설명은 전체를 그대로 보여 준다', (tester) async {
    await tester.pumpWidget(
      _app(
        const Drug(
          id: '100000001',
          name: '예시정 10mg',
          easyText: '하루에 한 번, 밥 먹고 나서 1알 드세요.',
        ),
      ),
    );

    expect(find.text('하루에 한 번, 밥 먹고 나서 1알 드세요.'), findsOneWidget);
    expect(find.text('경고'), findsNothing);
  });
}
