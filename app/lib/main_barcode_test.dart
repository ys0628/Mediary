import 'package:flutter/material.dart';

import 'core/screens/barcode_scan_screen.dart';
import 'core/theme/app_theme.dart';

/// 바코드로 약 찾기 화면만 실행 (flutter run -t lib/main_barcode_test.dart)
/// 서버 주소는 DrugApi 기본값(http://localhost:3000, adb reverse 필요)
void main() =>
    runApp(MaterialApp(theme: AppTheme.light, home: const BarcodeScanScreen()));
