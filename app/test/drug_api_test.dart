import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mediary/data/models/medicine.dart';
import 'package:mediary/services/drug_api.dart';

http.Response _json(Object body, int status) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  group('DrugApi.lookupBarcode', () {
    test('200 응답을 Medicine 으로 바꿀 수 있다 (한글 포함)', () async {
      late Uri called;
      final api = DrugApi(
        baseUrl: 'http://test',
        client: MockClient((req) async {
          called = req.url;
          return _json({
            'itemSeq': '200000001',
            'itemName': '테스트정',
            'basic': {'image': 'https://example.com/a.jpg'},
            'guide': {'useMethod': '1일 1회', 'easyText': null},
            'appearance': {'shape': '원형', 'color': '하양', 'printFront': 'AB'},
            'lookup': {'detail': 'included'},
          }, 200);
        }),
      );

      final doc = await api.lookupBarcode('8806439037301');
      final m = Medicine.fromDrugJson(doc);

      expect(called.toString(), 'http://test/api/barcode/8806439037301');
      expect(m.itemSeq, '200000001');
      expect(m.name, '테스트정');
      expect(m.image, 'https://example.com/a.jpg');
      expect(m.shape, '원형');
      expect(m.color, '하양');
      expect(m.printFront, 'AB');
      expect(m.useMethod, '1일 1회');
      expect(m.easyText, isNull);
    });

    test('오류 응답은 서버 message 를 담은 DrugApiException', () async {
      final api = DrugApi(
        baseUrl: 'http://test',
        client: MockClient(
          (_) async => _json({'message': '일치하는 의약품을 찾지 못했습니다.'}, 404),
        ),
      );

      expect(
        () => api.lookupBarcode('8800000000000'),
        throwsA(
          isA<DrugApiException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.message, 'message', '일치하는 의약품을 찾지 못했습니다.'),
        ),
      );
    });
  });

  group('DrugApi.fetchEasyText', () {
    test('easyText 가 있으면 돌려주고, 없으면 null', () async {
      var easy = '하루 한 번 드세요.';
      final api = DrugApi(
        baseUrl: 'http://test',
        client: MockClient(
          (_) async => _json({
            'status': easy.isEmpty ? 'no_source' : 'ok',
            'guide': {'easyText': easy.isEmpty ? null : easy},
          }, 200),
        ),
      );

      expect(await api.fetchEasyText('8806439037301'), '하루 한 번 드세요.');
      easy = '';
      expect(await api.fetchEasyText('8806439037301'), isNull);
    });
  });
}
