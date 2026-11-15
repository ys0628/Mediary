import 'dart:io';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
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
            OcrTestTab(),     // 2번째 탭: 한글 OCR 스캔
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
        return;
      }
    }
    // 의약품 코드가 아니면 아무것도 안 하고 계속 스캔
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
          child: MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
          ),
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
      final RecognizedText recognizedText = await textRecognizer.processImage(inputImage);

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
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
      );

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
                  onPressed: _isLoading ? null : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library),
                  label: const Text("갤러리 선택"),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : () => _pickImage(ImageSource.camera),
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