import 'package:flutter/material.dart';
import 'services/notification_service.dart';
import 'screens/notification_test_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  runApp(const MaterialApp(home: NotificationTestPage()));
}