import 'package:speech_to_text/speech_to_text.dart';

class SttService {
  final SpeechToText _speech = SpeechToText();
  Function(String)? _onStatus;
  bool _isInitialized = false;

  Future<bool> init({Function(String)? onStatus}) async {
    _onStatus = onStatus;
    if (!_isInitialized) {
      _isInitialized = await _speech.initialize(
        onError: (error) => print("STT Error: ${error.errorMsg} (permanent: ${error.permanent})"),
        onStatus: (status) {
          print("STT Status: $status");
          if (_onStatus != null) _onStatus!(status);
        },
      );
    }
    return _isInitialized;
  }

  Future<void> startListening(Function(String, bool) onResult, {Function(String)? onStatus}) async {
    if (!await init(onStatus: onStatus)) return;
    if (_speech.isListening) return;

    await _speech.listen(
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
      localeId: 'es_ES',
      listenFor: const Duration(seconds: 60),
      pauseFor: const Duration(seconds: 60), // Límite de 60 segundos de silencio
    );
  }

  Future<void> stopListening() async {
    await _speech.stop();
  }

  bool get isListening => _speech.isListening;
}
