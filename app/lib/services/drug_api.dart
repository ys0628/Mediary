import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// 서버 API 오류. message 는 서버가 보낸 안내 문구(없으면 상태 코드 설명)
class DrugApiException implements Exception {
  final int? statusCode;
  final String message;
  const DrugApiException(this.message, {this.statusCode});

  @override
  String toString() => statusCode == null ? message : '[$statusCode] $message';
}

/// Mediary 서버(server/server.js) 호출
///
/// 서버 주소는 실행할 때 정한다. 기본값은 http://localhost:3000
///   - USB 연결 폰:  adb reverse tcp:3000 tcp:3000  한 번 실행 후 기본값 그대로
///   - 같은 Wi-Fi:   `flutter run --dart-define=API_BASE_URL=http://(PC의 IP):3000`
class DrugApi {
  static const defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000',
  );

  final String baseUrl;
  final http.Client _client;

  DrugApi({String? baseUrl, http.Client? client})
    : baseUrl = baseUrl ?? defaultBaseUrl,
      _client = client ?? http.Client();

  /// 바코드 → 통합 의약품 문서 (GET /api/barcode/:barcode)
  /// 응답 모양은 assets/mock/drugs_mock.json 한 항목과 같다 (Medicine.fromDrugJson 으로 변환)
  Future<Map<String, dynamic>> lookupBarcode(String barcode) => _getJson(
    '/api/barcode/${Uri.encodeComponent(barcode)}',
    timeout: const Duration(seconds: 60),
  );

  /// 쉬운 복약 안내 (GET /api/barcode/:barcode/easy-guide). 만들 수 없으면 null
  /// 처음 요청한 약은 Gemini 가 글을 만드느라 몇 초 걸린다.
  Future<String?> fetchEasyText(String barcode) async {
    final body = await _getJson(
      '/api/barcode/${Uri.encodeComponent(barcode)}/easy-guide',
      timeout: const Duration(seconds: 90),
    );
    final guide = body['guide'];
    final text = guide is Map ? guide['easyText'] : null;
    if (text is String && text.trim().isNotEmpty) return text;
    debugPrint('[API] 쉬운 안내 없음: ${body['status']} ${body['message']}');
    return null;
  }

  Future<Map<String, dynamic>> _getJson(
    String path, {
    required Duration timeout,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final http.Response res;
    try {
      res = await _client.get(uri).timeout(timeout);
    } catch (e) {
      throw DrugApiException('서버에 연결하지 못했어요 ($uri): $e');
    }

    Object? body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      body = null;
    }

    if (res.statusCode != 200) {
      final msg = body is Map && body['message'] is String
          ? body['message'] as String
          : '서버 오류';
      throw DrugApiException(msg, statusCode: res.statusCode);
    }
    if (body is! Map<String, dynamic>) {
      throw DrugApiException('서버 응답 형식이 올바르지 않아요', statusCode: res.statusCode);
    }
    return body;
  }
}
