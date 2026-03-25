import 'package:flutter_tts/flutter_tts.dart';

class TtsService {
  final FlutterTts _flutterTts = FlutterTts();
  bool _isInitialized = false;

  TtsService() {
    _initTts();
  }

  Future<void> _initTts() async {
    await _flutterTts.setLanguage("es-ES");
    await _flutterTts.setSpeechRate(0.42); // Relaxed, human-like pace
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0); // Neutral pitch for natural sound
    await _flutterTts.awaitSpeakCompletion(true); // Makes speak() truly awaitable

    // Try to select the best available Spanish voice (neural/enhanced)
    await _selectBestSpanishVoice();

    _isInitialized = true;
  }

  /// Scans available voices and picks the highest quality Spanish voice.
  /// Prefers neural/enhanced voices over standard ones.
  Future<void> _selectBestSpanishVoice() async {
    try {
      final List<dynamic> voices = await _flutterTts.getVoices;
      if (voices.isEmpty) return;

      // Filter Spanish voices
      final spanishVoices = voices.where((voice) {
        final locale = (voice['locale'] ?? voice['language'] ?? '').toString().toLowerCase();
        return locale.startsWith('es');
      }).toList();

      if (spanishVoices.isEmpty) return;

      // Prioritize neural/enhanced/premium voices by checking the name
      // Common patterns: "es-ES-Neural2-A", "es-es-x-eea-network", "enhanced", etc.
      final priorityKeywords = ['neural', 'enhanced', 'premium', 'wavenet', 'network'];

      Map<String, String>? bestVoice;
      for (final voice in spanishVoices) {
        final name = (voice['name'] ?? '').toString().toLowerCase();
        final isHighQuality = priorityKeywords.any((keyword) => name.contains(keyword));

        if (isHighQuality) {
          bestVoice = {
            'name': voice['name'].toString(),
            'locale': (voice['locale'] ?? voice['language'] ?? 'es-ES').toString(),
          };
          break; // Found a high-quality voice, use it
        }
      }

      // If no high-quality found, pick the first Spanish voice available
      bestVoice ??= {
        'name': spanishVoices.first['name'].toString(),
        'locale': (spanishVoices.first['locale'] ?? spanishVoices.first['language'] ?? 'es-ES').toString(),
      };

      await _flutterTts.setVoice(bestVoice);
      print("TTS Voice selected: ${bestVoice['name']} (${bestVoice['locale']})");
    } catch (e) {
      print("TTS: Could not select specific voice, using default. Error: $e");
    }
  }

  Future<void> speak(String text) async {
    if (!_isInitialized) {
      // Wait briefly for init to complete on first call
      await Future.delayed(const Duration(milliseconds: 300));
    }
    await _flutterTts.speak(text);
  }

  Future<void> stop() async {
    await _flutterTts.stop();
  }

  /// Returns the list of available voices for debugging / future UI selection
  Future<List<Map<String, String>>> getAvailableVoices() async {
    final List<dynamic> voices = await _flutterTts.getVoices;
    return voices.map((v) => {
      'name': v['name']?.toString() ?? 'unknown',
      'locale': (v['locale'] ?? v['language'] ?? 'unknown').toString(),
    }).toList();
  }

  void setCompletionHandler(Function handler) {
    _flutterTts.setCompletionHandler(() {
      handler();
    });
  }
}
