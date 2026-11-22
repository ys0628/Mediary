import 'package:flutter_tts/flutter_tts.dart';

/// 쉬운 설명을 소리로 읽어주는 서비스.
/// 화면에서는 TtsService 하나를 만들어서 speak / stop 만 부르면 된다.
class TtsService {
  final FlutterTts _tts = FlutterTts();

  bool _isInitialized = false;

  // TTS 초기 설정 (한 번만 실행)
  Future<void> init() async {
    if (_isInitialized) return;

    await _tts.setLanguage('ko-KR');
    await _tts.setSpeechRate(0.6); // 느리게 (기기마다 다르니 직접 들어 보고 조절)
    await _tts.setPitch(1.0);

    _isInitialized = true;
  }

  // 이 기기에서 한국어 음성을 쓸 수 있는지 확인
  Future<bool> isKoreanAvailable() async {
    final result = await _tts.isLanguageAvailable('ko-KR');
    return result == true || result == 1; // 플랫폼에 따라 true 또는 1로 반환됨
  }

  // 쉬운 설명 읽기
  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;

    await init();
    await _tts.stop(); // 이전에 읽던 소리가 있으면 끊고 새로 읽기
    await _tts.speak(text);
  }

  // 음성 읽기 중지
  Future<void> stop() async {
    await _tts.stop();
  }
}