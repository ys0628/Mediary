import 'package:flutter/material.dart';
import 'utils/medicine_db_test.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await runMedicineDbTest();
  runApp(const MaterialApp(
    home: Scaffold(body: Center(child: Text('DB 테스트 완료 - 콘솔 확인'))),
  ));
}