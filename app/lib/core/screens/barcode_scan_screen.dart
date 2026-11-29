import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../services/drug_api.dart';
import '../../services/drug_lookup.dart';
import '../../utils/barcode_utils.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'drug_detail_screen.dart';

/// 바코드로 약 찾기: 약 상자 바코드를 찍으면 서버에서 약 정보를 받아 약 상세 화면으로 넘어간다
class BarcodeScanScreen extends StatefulWidget {
  /// 테스트용: 넘기지 않으면 실제 서버(DrugApi 기본 주소)를 쓴다
  final DrugApi? api;

  const BarcodeScanScreen({super.key, this.api});

  @override
  State<BarcodeScanScreen> createState() => _BarcodeScanScreenState();
}

class _BarcodeScanScreenState extends State<BarcodeScanScreen> {
  final MobileScannerController _camera = MobileScannerController();
  late final DrugApi _api = widget.api ?? DrugApi();

  bool _busy = false; // 바코드를 읽어 조회 중 (그동안 들어오는 감지는 무시)
  String? _progress; //  조회 중 안내 문구
  String? _error; //     조회 실패 안내 문구

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_busy) return;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw == null) continue;
      final code = BarcodeUtils.toStandardCode(raw);
      if (code != null) {
        _lookup(code);
        return;
      }
    }
    // 국내 의약품 바코드(880…)가 아니면 무시하고 계속 찍는다
  }

  /// 바코드 → 서버 조회 → (쉬운 설명이 없으면 만들어 달라고 요청) → 약 상세 화면
  Future<void> _lookup(String barcode) async {
    setState(() {
      _busy = true;
      _error = null;
      _progress = '약 정보를 불러오는 중이에요…';
    });
    await _camera.stop();

    try {
      final drug = await lookupDrugByBarcode(
        barcode,
        api: _api,
        onProgress: (msg) {
          if (mounted) setState(() => _progress = msg);
        },
      );

      if (!mounted) return;
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => DrugDetailScreen(drug: drug)));
      // 상세 화면에서 돌아오면 다른 약을 바로 찍을 수 있게
      if (mounted) await _restart();
    } catch (e) {
      debugPrint('[바코드 조회] 실패 $barcode: $e');
      if (!mounted) return;
      setState(() {
        _progress = null;
        _error = e is DrugApiException ? e.message : '약 정보를 불러오지 못했어요.';
      });
    }
  }

  Future<void> _restart() async {
    setState(() {
      _busy = false;
      _progress = null;
      _error = null;
    });
    try {
      await _camera.start();
    } catch (e) {
      // 이미 켜져 있는 경우 등 (직접 입력 후 다시 찍기)
      debugPrint('[바코드 조회] 카메라 시작: $e');
    }
  }

  /// 카메라 없이 바코드 숫자를 직접 입력 (상자가 없을 때, 테스트할 때)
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
      setState(() => _error = '국내 의약품 바코드(880으로 시작하는 13자리)가 아니에요.');
      return;
    }
    await _lookup(code);
  }

  @override
  Widget build(BuildContext context) {
    final message = _error ?? _progress ?? '약 상자의 바코드를 네모 칸 안에 비춰 주세요';

    return Scaffold(
      appBar: AppBar(title: const Text('바코드로 찾기')),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(controller: _camera, onDetect: _onDetect),
                // 바코드를 맞출 안내 칸
                Center(
                  child: Container(
                    width: 280,
                    height: 160,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.onPrimary, width: 3),
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                if (_progress != null)
                  const ColoredBox(
                    color: Colors.black45,
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(21, 20, 21, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.itemTitle.copyWith(
                      color: _error != null
                          ? AppColors.error
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_error != null)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 52),
                      ),
                      onPressed: _restart,
                      child: const Text('다시 찍기'),
                    ),
                  TextButton(
                    onPressed: _progress != null ? null : _typeBarcode,
                    child: const Text('바코드 숫자로 직접 입력'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
