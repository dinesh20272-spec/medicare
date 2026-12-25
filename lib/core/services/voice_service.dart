import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  VoiceService._();
  static final VoiceService instance = VoiceService._();

  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;
  bool _available = false;

  Future<bool> init() async {
    if (_initialized) return _available;
    try {
      _available = await _speech.initialize();
    } catch (_) {
      _available = false;
    }
    _initialized = true;
    return _available;
  }

  Future<List<LocaleName>> getLocales() async {
    final ok = await init();
    if (!ok) return [];
    try {
      return await _speech.locales();
    } catch (_) {
      return [];
    }
  }

  bool get isListening => _speech.isListening;

  Future<void> startListening({
    String? localeId,
    required void Function(String text, bool isFinal) onResult,
    required void Function(String error) onError,
  }) async {
    final ok = await init();
    if (!ok) {
      onError(
        'Voice recognition is not available on this device or browser. Please enter the medicine name manually.',
      );
      return;
    }
    try {
      await _speech.listen(
        localeId: localeId,
        listenFor: const Duration(seconds: 15),
        pauseFor: const Duration(seconds: 3),
        onResult: (result) {
          onResult(result.recognizedWords, result.finalResult);
        },
      );
    } catch (e) {
      onError('Could not start voice recognition: $e');
    }
  }

  Future<void> stopListening() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
  }
}
