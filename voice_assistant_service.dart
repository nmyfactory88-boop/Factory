import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceAssistantService {
  VoiceAssistantService._();
  static final VoiceAssistantService instance = VoiceAssistantService._();

  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _isInitialized = false;

  Future<bool> init() async {
    if (_isInitialized) return true;
    final available = await _stt.initialize();
    await _tts.setLanguage('ar-EG');
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.0);
    _isInitialized = available;
    return available;
  }

  Future<void> startListening({
    required void Function(String recognizedText) onResult,
    required void Function() onDone,
  }) async {
    final ready = await init();
    if (!ready) {
      onDone();
      return;
    }

    await _stt.listen(
      localeId: 'ar_EG',
      listenMode: ListenMode.dictation,
      onResult: (result) {
        onResult(result.recognizedWords);
        if (result.finalResult) {
          onDone();
        }
      },
    );
  }

  Future<void> stopListening() async {
    await _stt.stop();
  }

  Future<void> speak(String text) async {
    await _tts.stop();
    await _tts.speak(text);
  }
}
