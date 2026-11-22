import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import 'mock_drug_repository.dart';
import '../core/screens/drug_detail_screen.dart';

void main() => runApp(const DevApp());

class DevApp extends StatelessWidget {
  const DevApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(theme: AppTheme.light, home: const TestHomeScreen());
  }
}

/// 테스트할 화면들로 이동하는 목록 페이지
class TestHomeScreen extends StatelessWidget {
  const TestHomeScreen({super.key});

  void _todo(BuildContext context, String name) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$name 화면은 아직 안 만들었어요')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('테스트 페이지')),
      body: Padding(
        padding: const EdgeInsets.all(21),
        child: Column(
          children: [
            ElevatedButton(
                onPressed: () async {
                  final drug = await MockDrugRepository().getById('100000001');
                  if (drug == null || !context.mounted) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DrugDetailScreen(drug: drug),
                    ),
                  );
                },
              child: const Text('약 상세 (TTS)'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => _todo(context, '알림 약 목록'),
              child: const Text('알림 약 목록'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => _todo(context, '복용 기록'),
              child: const Text('복용 기록 확인'),
            ),
          ],
        ),
      ),
    );
  }
}
