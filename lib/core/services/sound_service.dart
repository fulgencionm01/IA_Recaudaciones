import 'package:audioplayers/audioplayers.dart';

class SoundService {
  final AudioPlayer _player = AudioPlayer();

  Future<void> playBeep() async {
    try {
      // Intentamos el sonido local primero (el más fiable en Chrome)
      await _player.play(AssetSource('sounds/beep.mp3'));
    } catch (e) {
      print("Aviso: No se encontró 'assets/sounds/beep.mp3', usando fallback remoto.");
      try {
        await _player.play(UrlSource('https://assets.mixkit.co/active_storage/sfx/2571/2571-preview.mp3'));
      } catch (e2) {
        print("Error en audio: $e2");
      }
    }
  }
}
