class BarcodeUtils {
  /// 스캔 원본 값 → 13자리 의약품 표준코드 (아니면 null)
  static String? toStandardCode(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');

    // GS1 DataMatrix: 01 + 14자리 GTIN (일부 약 포장에 사용)
    final gtin = RegExp(r'^01(\d{14})').firstMatch(digits)?.group(1);
    final code = gtin != null ? gtin.substring(1) : digits;

    if (code.length != 13 || !code.startsWith('880')) return null;
    return isValidEan13(code) ? code : null;
  }

  static bool isValidEan13(String code) {
    if (!RegExp(r'^\d{13}$').hasMatch(code)) return false;
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      final d = int.parse(code[i]);
      sum += (i % 2 == 0) ? d : d * 3;
    }
    return (10 - sum % 10) % 10 == int.parse(code[12]);
  }
}