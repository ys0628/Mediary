import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../core/screens/drug_detail_screen.dart';
import '../core/theme/app_theme.dart';
import '../services/drug_api.dart';
import '../services/drug_lookup.dart';
import '../utils/barcode_utils.dart';

class CameraTestMainPage extends StatelessWidget {
  const CameraTestMainPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2, // 2개의 탭 (바코드, OCR)
      child: Scaffold(
        appBar: AppBar(
          title: const Text('카메라 모듈 통합 테스트'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.qr_code_scanner), text: '바코드 스캔'),
              Tab(icon: Icon(Icons.document_scanner), text: '한글 OCR'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            BarcodeTestTab(), // 1번째 탭: 바코드 스캔
            OcrTestTab(), // 2번째 탭: 한글 OCR 스캔
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 1. 바코드 테스트 탭 (중복 처리 방지 + 표준코드 변환)
// ==========================================
class BarcodeTestTab extends StatefulWidget {
  const BarcodeTestTab({super.key});

  @override
  State<BarcodeTestTab> createState() => _BarcodeTestTabState();
}

class _BarcodeTestTabState extends State<BarcodeTestTab> {
  final MobileScannerController _controller = MobileScannerController();
  bool _handled = false; // 이미 처리했는지 표시
  bool _looking = false; // 서버에서 약 정보를 받는 중 (직접 입력 버튼 막기)
  String result = '약 상자의 바코드를 비춰 주세요';

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return; // 처리 후 들어오는 감지는 무시

    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw == null) continue;

      final code = BarcodeUtils.toStandardCode(raw);
      debugPrint('감지: $raw (${b.format}) → $code');

      if (code != null) {
        _handled = true;
        _controller.stop(); // 카메라 멈춤
        setState(() {
          result = '표준코드: $code\n원본: $raw\n형식: ${b.format}';
        });
        debugPrint('처리 완료: $code');
        _openDrugDetail(code);
        return;
      }
    }
    // 의약품 코드가 아니면 아무것도 안 하고 계속 스캔
  }

  // 표준코드 → 서버에서 약 정보 조회 → 약 상세 화면 ('내 약에 추가하기' 버튼 포함)
  Future<void> _openDrugDetail(String code) async {
    setState(() => _looking = true);
    try {
      final drug = await lookupDrugByBarcode(
        code,
        onProgress: (msg) {
          if (mounted) setState(() => result = '표준코드: $code\n$msg');
        },
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          // 이 테스트 페이지는 앱 테마 없이 실행되므로, 상세 화면에만 앱 테마를 입힌다
          builder: (_) => Theme(
            data: AppTheme.light,
            child: DrugDetailScreen(drug: drug),
          ),
        ),
      );
      // 상세 화면에서 돌아오면 바로 다음 약을 찍을 수 있게
      if (mounted) _rescan();
    } catch (e) {
      debugPrint('약 조회 실패 $code: $e');
      if (!mounted) return;
      setState(() {
        result =
            '표준코드: $code\n조회 실패: '
            '${e is DrugApiException ? e.message : '약 정보를 불러오지 못했어요.'}';
      });
    } finally {
      if (mounted) setState(() => _looking = false);
    }
  }

  // 카메라 없이 바코드 숫자를 직접 입력해서 조회 (약 상자가 없을 때, 테스트할 때)
  Future<void> _typeBarcode() async {
    final input = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('바코드 직접 입력'),
        content: TextField(
          controller: input,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: '예: 8806439037301'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, input.text),
            child: const Text('찾기'),
          ),
        ],
      ),
    );
    input.dispose();
    if (raw == null || raw.trim().isEmpty || !mounted) return;

    final code = BarcodeUtils.toStandardCode(raw);
    if (code == null) {
      setState(() => result = '국내 의약품 바코드(880으로 시작하는 13자리)가 아니에요.\n입력: $raw');
      return;
    }
    _handled = true;
    _controller.stop(); // 조회하는 동안 카메라가 다른 바코드를 읽지 않게
    setState(() => result = '표준코드: $code (직접 입력)');
    await _openDrugDetail(code);
  }

  void _rescan() {
    setState(() {
      _handled = false;
      result = '약 상자의 바코드를 비춰 주세요';
    });
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: MobileScanner(controller: _controller, onDetect: _onDetect),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Column(
              children: [
                Text(
                  result,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _handled ? _rescan : null,
                  child: const Text('다시 찍기'),
                ),
                TextButton(
                  onPressed: _looking ? null : _typeBarcode,
                  child: const Text('바코드 숫자로 직접 입력'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ==========================================
// 2. 한글 OCR 테스트 탭 (네이티브 크래시 및 메모리 해제 보완)
// ==========================================
class OcrTestTab extends StatefulWidget {
  const OcrTestTab({super.key});

  @override
  State<OcrTestTab> createState() => _OcrTestTabState();
}

class _OcrTestTabState extends State<OcrTestTab> {
  File? _imageFile;
  String _recognizedText = '아래 버튼을 눌러 사진을 선택/촬영해 주세요.';
  bool _isLoading = false;

  final ImagePicker _picker = ImagePicker();

  // 1. OCR 인식 처리 함수 (호출 시 생성 후 즉시 close 처리)
  Future<void> _processImage(String filePath) async {
    setState(() {
      _isLoading = true;
      _recognizedText = '한글 텍스트를 분석 중입니다...';
    });

    // C++ 네이티브 리소스 튕김 방지를 위해 실행 시점에 인식기 생성
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.korean);

    try {
      final inputImage = InputImage.fromFilePath(filePath);
      final RecognizedText recognizedText = await textRecognizer.processImage(
        inputImage,
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _recognizedText = recognizedText.text.isEmpty
            ? '인식된 텍스트가 없습니다.'
            : recognizedText.text;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _recognizedText = 'OCR 인식 중 오류 발생: $e';
      });
    } finally {
      // ⚠️ 핵심: 작업 완료 직후 네이티브 C++ 메모리 즉시 해제
      await textRecognizer.close();
    }
  }

  // 2. 갤러리/카메라 사진 선택 함수
  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(source: source);

      if (pickedFile == null) return;

      setState(() {
        _imageFile = File(pickedFile.path);
      });

      await _processImage(pickedFile.path);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _recognizedText = '이미지 불러오기 중 오류 발생: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 220,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey),
              borderRadius: BorderRadius.circular(8.0),
            ),
            child: _imageFile != null
                ? Image.file(_imageFile!, fit: BoxFit.cover)
                : const Center(child: Text("선택된 사진이 없습니다.")),
          ),
          const SizedBox(height: 12),

          // 갤러리 및 카메라 선택 버튼
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isLoading
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library),
                  label: const Text("갤러리 선택"),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isLoading
                      ? null
                      : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt),
                  label: const Text("카메라 촬영"),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          const Text(
            "[ OCR 추출 텍스트 결과 ]",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12.0),
            decoration: BoxDecoration(
              color: Colors.grey[200],
              borderRadius: BorderRadius.circular(8.0),
            ),
            child: Text(
              _recognizedText,
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
