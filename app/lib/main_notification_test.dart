import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'services/notification_service.dart';
import 'screens/notification_test_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  // dev_main.dart 와 같은 앱 테마 (카드·버튼·글자 모양)
  runApp(
    MaterialApp(theme: AppTheme.light, home: const NotificationTestPage()),
  );
}
