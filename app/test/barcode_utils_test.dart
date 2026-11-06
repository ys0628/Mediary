import 'package:flutter_test/flutter_test.dart';
import 'package:mediary/utils/barcode_utils.dart';

void main() {
  const tylenolCode = '8806723002312';

  group('BarcodeUtils.toStandardCode', () {
    test('타이레놀 EAN-13은 그대로 통과', () {
      expect(BarcodeUtils.toStandardCode(tylenolCode), tylenolCode);
    });

    test('검증번호가 틀리면 null', () {
      final last = int.parse(tylenolCode[12]);
      final wrong = '${tylenolCode.substring(0, 12)}${(last + 1) % 10}';
      expect(BarcodeUtils.toStandardCode(wrong), isNull);
    });

    test('880으로 시작하지 않는 일반 상품 바코드는 null', () {
      expect(BarcodeUtils.toStandardCode('4006381333931'), isNull);
    });

    test('GS1 DataMatrix 형식에서 표준코드 추출', () {
      final gs1 = '010$tylenolCode' '17271231';
      expect(BarcodeUtils.toStandardCode(gs1), tylenolCode);
    });
  });
}