import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/services/stt_service.dart';
import '../core/services/tts_service.dart';
import '../core/services/api_service.dart';
import '../core/services/sound_service.dart';
import '../core/db/database.dart';
import 'package:drift/drift.dart' as d;

enum ConversationalState {
  initial,
  speaking,         // TTS is talking
  listening,        // STT is listening
  confirmingAll,    // Final confirmation before execution
  correctingField,  // Asking which field to correct
  executing,        // Hitting execute mock API
  askingEmail,      // Waiting for OK to email
  emailing,         // Hitting email mock API
  success,          // Done
}

enum CollectionStep {
  salon,
  motivo,
  tecnico,
  tipoClave,
  done,
}

class CollectedData {
  String? salon;
  String? motivo;
  String? tecnico;
  String? tipoClave;

  bool get isComplete =>
      salon != null && motivo != null && tecnico != null && tipoClave != null;

  void clear() {
    salon = null;
    motivo = null;
    tecnico = null;
    tipoClave = null;
  }

  String? getField(CollectionStep step) {
    switch (step) {
      case CollectionStep.salon:
        return salon;
      case CollectionStep.motivo:
        return motivo;
      case CollectionStep.tecnico:
        return tecnico;
      case CollectionStep.tipoClave:
        return tipoClave;
      case CollectionStep.done:
        return null;
    }
  }

  void setField(CollectionStep step, String? value) {
    switch (step) {
      case CollectionStep.salon:
        salon = value;
        break;
      case CollectionStep.motivo:
        motivo = value;
        break;
      case CollectionStep.tecnico:
        tecnico = value;
        break;
      case CollectionStep.tipoClave:
        tipoClave = value;
        break;
      case CollectionStep.done:
        break;
    }
  }
}

class ConversationalProvider extends ChangeNotifier {
  final SttService _sttService = SttService();
  final TtsService _ttsService = TtsService();
  final ApiService _apiService = ApiService();
  final SoundService _soundService = SoundService();
  final AppDatabase _db;

  ConversationalProvider(this._db);

  ConversationalState _state = ConversationalState.initial;
  ConversationalState get state => _state;

  CollectionStep _currentStep = CollectionStep.salon;
  CollectionStep get currentStep => _currentStep;

  final CollectedData _data = CollectedData();
  CollectedData get collectedData => _data;

  String _lastRecognizedText = "";
  String get lastRecognizedText => _lastRecognizedText;

  // Temporary value pending confirmation
  String? _pendingValue;

  // Flag: are we re-collecting a single corrected field?
  bool _isCorrectingField = false;

  // Guard to prevent double processing of same transcription
  bool _isProcessingTranscription = false;

  // Timer for validation timeout (when user says something not in DB)
  Timer? _validationTimer;

  // --- Public API ---

  Future<void> startConversation() async {
    _data.clear();
    _currentStep = CollectionStep.salon;
    _pendingValue = null;
    _isCorrectingField = false;
    _lastRecognizedText = "";
    notifyListeners();
    await _askForCurrentParameter();
  }

  Future<void> stopConversation() async {
    await _sttService.stopListening();
    await _ttsService.stop();
    _data.clear();
    _lastRecognizedText = "";
    _pendingValue = null;
    _isCorrectingField = false;
    _currentStep = CollectionStep.salon;
    _validationTimer?.cancel();
    _setState(ConversationalState.initial);
  }

  // --- Flow Logic ---

  Future<void> _askForCurrentParameter() async {
    final prompt = _getQuestionForStep(_currentStep);
    await _speakAndListen(prompt, ConversationalState.listening);
  }

  String _getQuestionForStep(CollectionStep step) {
    switch (step) {
      case CollectionStep.salon:
        return "Hola, vamos a generar una clave de recaudación. ¿Para qué salón?";
      case CollectionStep.motivo:
        return "¿Cuál es el motivo?";
      case CollectionStep.tecnico:
        return "¿Nombre del técnico?";
      case CollectionStep.tipoClave:
        return "¿Tipo de clave?";
      case CollectionStep.done:
        return "";
    }
  }

  String _getFieldLabel(CollectionStep step) {
    switch (step) {
      case CollectionStep.salon:
        return "salón";
      case CollectionStep.motivo:
        return "motivo";
      case CollectionStep.tecnico:
        return "técnico";
      case CollectionStep.tipoClave:
        return "tipo de clave";
      case CollectionStep.done:
        return "";
    }
  }

  CollectionStep _nextStep(CollectionStep current) {
    switch (current) {
      case CollectionStep.salon:
        return CollectionStep.motivo;
      case CollectionStep.motivo:
        return CollectionStep.tecnico;
      case CollectionStep.tecnico:
        return CollectionStep.tipoClave;
      case CollectionStep.tipoClave:
        return CollectionStep.done;
      case CollectionStep.done:
        return CollectionStep.done;
    }
  }

  Future<void> _processHeardText(String text, bool isFinal) async {
    // Guard: already processing or in a state that doesn't accept input
    if (_isProcessingTranscription) return;
    
    // Si estamos finalizando o es un resultado parcial pero ya procesado
    if (_state != ConversationalState.listening && _state != ConversationalState.confirmingAll && _state != ConversationalState.correctingField && _state != ConversationalState.askingEmail) {
      return;
    }

    _lastRecognizedText = text;
    notifyListeners();

    if (_state == ConversationalState.listening) {
      // Limpiar y comprobar
      final value = _cleanupValue(text, _currentStep);
      final canonicalValue = await _validateWithDatabase(value, _currentStep, isFinal);

      // Eager Validation: Si es válido en este instante (incluso si isFinal es false), forzamos salto!
      if (canonicalValue != null) {
        _isProcessingTranscription = true;
        _validationTimer?.cancel();
        await _sttService.stopListening();
        _commitValueAndAdvance(canonicalValue);
        return;
      }

      // Si no es válido y hay texto reconocido (y no estamos ya procesando), arrancamos timeout de "no coincide"
      if (text.trim().isNotEmpty && !_isProcessingTranscription) {
        _validationTimer?.cancel();
        _validationTimer = Timer(const Duration(seconds: 3), () async {
          if (_state == ConversationalState.listening && !_isProcessingTranscription) {
            _isProcessingTranscription = true;
            await _sttService.stopListening();
            await _speakAndListen(
              "Lo que estás diciendo no coincide con la base de datos. ¿Podrías repetirlo?",
              ConversationalState.listening,
            );
            _isProcessingTranscription = false;
          }
        });
      }

      // Si STT dice que ha terminado de escuchar por silencio pero el dato es inválido
      if (isFinal && canonicalValue == null) {
        _validationTimer?.cancel();
        await _sttService.stopListening();
        await _speakAndListen(
          "Lo siento, no encuentro ese ${_getFieldLabel(_currentStep)} en la base de datos. ¿Podrías repetirlo?",
          ConversationalState.listening,
        );
      }
    } else if (isFinal) {
      // Si estamos en confirmaciones finales, SÓLO procesamos cuando el STT marque isFinal, 
      // ya que la respuesta suele ser "sí" o "no" y necesitamos la frase entera para decidir.
      _isProcessingTranscription = true;
      await _sttService.stopListening();
      if (_state == ConversationalState.confirmingAll) {
        if (_isAffirmative(text)) {
          await _executeKeyGeneration();
        } else if (_isNegative(text)) {
          await _speakAndListen(
            "¿Qué dato quieres cambiar? Salón, motivo, técnico o tipo de clave.",
            ConversationalState.correctingField,
          );
        } else {
          await _speakAndListen(
            "No te he entendido. ¿Confirmamos la generación de la clave?",
            ConversationalState.confirmingAll,
          );
        }
      } else if (_state == ConversationalState.correctingField) {
        final step = _identifyFieldFromText(text);
        if (step != null) {
          _currentStep = step;
          _isCorrectingField = true;
          _data.setField(step, null);
          notifyListeners();
          await _speakAndListen(
            "Dime el nuevo valor para ${_getFieldLabel(step)}.",
            ConversationalState.listening,
          );
        } else {
          await _speakAndListen(
            "No te he entendido. ¿Qué dato cambias? Salón, motivo, técnico o tipo de clave.",
            ConversationalState.correctingField,
          );
        }
      } else if (_state == ConversationalState.askingEmail) {
        if (_isAffirmative(text)) {
          await _sendEmail();
        } else {
          _setState(ConversationalState.success);
          await _ttsService.speak("Perfecto, proceso finalizado.");
        }
      }
      
      _isProcessingTranscription = false;
    }
  }

  Future<void> _commitValueAndAdvance(String value) async {
    _data.setField(_currentStep, value);

    if (_isCorrectingField) {
      _isCorrectingField = false;
      _currentStep = CollectionStep.done;
      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 500));
      await _doFinalConfirmation();
    } else {
      _currentStep = _nextStep(_currentStep);
      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 500));

      if (_currentStep == CollectionStep.done) {
        await _doFinalConfirmation();
      } else {
        await _askForCurrentParameter();
      }
    }
    _isProcessingTranscription = false;
  }

  Future<void> _doFinalConfirmation() async {
    final summary = "Perfecto, te resumo: "
        "Salón ${_data.salon}, "
        "motivo ${_data.motivo}, "
        "técnico ${_data.tecnico}, "
        "tipo de clave ${_data.tipoClave}. "
        "¿Generamos la clave?";
    await _speakAndListen(summary, ConversationalState.confirmingAll);
  }

  // Called via UI button to manually confirm and show JSON
  Future<void> confirmAndGenerateJson() async {
    await _sttService.stopListening();
    await _ttsService.stop();
    await _executeKeyGeneration();
  }

  Future<void> _executeKeyGeneration() async {
    _setState(ConversationalState.executing);
    await _ttsService.speak("Generando clave, por favor espera.");

    final success = await _apiService.generateKey({
      'salon': _data.salon!,
      'motivo': _data.motivo!,
      'tecnico': _data.tecnico!,
      'tipo_clave': _data.tipoClave!,
    });

    if (success) {
      await _speakAndListen(
        "¡Clave generada con éxito! ¿Deseas enviarla por email al técnico ${_data.tecnico}?",
        ConversationalState.askingEmail,
      );
    } else {
      await _speakAndListen(
        "Hubo un error al generar la clave. ¿Deseas intentarlo de nuevo?",
        ConversationalState.confirmingAll,
      );
    }
  }

  Future<void> _sendEmail() async {
    _setState(ConversationalState.emailing);
    await _ttsService.speak("Enviando email al técnico.");

    final success = await _apiService.sendEmail(_data.tecnico!);

    _setState(ConversationalState.success);
    if (success) {
      await _ttsService.speak(
        "Email enviado correctamente. Proceso completado. Que tengas un buen viaje.",
      );
    } else {
      await _ttsService.speak(
        "La clave se generó pero hubo un error enviando el email. Proceso completado.",
      );
    }
  }

  // --- Helpers ---

  Future<void> _speakAndListen(
      String prompt, ConversationalState nextListeningState) async {
    _setState(ConversationalState.speaking);
    await _ttsService.speak(prompt);

    // Small buffer for audio hardware transition
    await Future.delayed(const Duration(milliseconds: 300));

    _setState(nextListeningState);
    
    // Reproducir sonido de alerta para el usuario
    await _soundService.playBeep();
    
    await _sttService.startListening(
      (text, isFinal) {
        _processHeardText(text, isFinal);
      },
      onStatus: (status) async {
        if (status == 'done' || status == 'notListening') {
          // Si el micro se cierra y seguimos esperando este parámetro (y no estamos procesando el anterior)
          if (!_isProcessingTranscription && 
              (_state == ConversationalState.listening || 
               _state == ConversationalState.confirmingAll || 
               _state == ConversationalState.correctingField)) {
            
            // Si no hemos procesado nada final, lanzamos el re-intento
            _handleTimeout();
          }
        }
      },
    );
  }

  Future<void> _handleTimeout() async {
    // Evitar bucles si ya estamos hablando o procesando
    if (_state == ConversationalState.speaking) return;

    print("Timeout de escucha detectado. Reiniciando parámetro...");
    
    String message = "Perdona, no te he oído bien. ";
    switch (_currentStep) {
      case CollectionStep.salon:
        message += "¿Me repites el salón?";
        break;
      case CollectionStep.motivo:
        message += "¿Cuál es el motivo?";
        break;
      case CollectionStep.tecnico:
        message += "¿Cómo se llama el técnico?";
        break;
      case CollectionStep.tipoClave:
        message += "¿Qué tipo de clave necesitas?";
        break;
      case CollectionStep.done:
        message += "¿Confirmas los datos o quieres cambiar algo?";
        break;
    }

    await _speakAndListen(message, _state);
  }

  void _setState(ConversationalState newState) {
    if (newState != ConversationalState.listening) {
      _validationTimer?.cancel();
    }
    _state = newState;
    notifyListeners();
  }

  bool _isAffirmative(String text) {
    final t = text.toLowerCase();
    return t.contains("sí") ||
        t.contains("si") ||
        t.contains("vale") ||
        t.contains("correcto") ||
        t.contains("exacto") ||
        t.contains("afirmativo") ||
        t.contains("confirmar") ||
        t.contains("confirma") ||
        t.contains("confirmado") ||
        t.contains("adelante") ||
        t.contains("perfecto") ||
        t.contains("ok");
  }

  bool _isNegative(String text) {
    final t = text.toLowerCase();
    return t.contains("no") ||
        t.contains("incorrecto") ||
        t.contains("mal") ||
        t.contains("negativo");
  }

  /// Cleans up the raw speech text for the given field.
  /// Capitalizes properly and removes filler words.
  String _cleanupValue(String text, CollectionStep step) {
    String cleaned = text.trim();

    // Remove common filler starts
    final fillers = [
      'el salón es ',
      'el salón ',
      'salón ',
      'el balón es ',
      'el balón ',
      'balón ',
      'el motivo es ',
      'el motivo ',
      'motivo ',
      'por ',
      'el técnico es ',
      'el técnico se llama ',
      'el técnico ',
      'técnico ',
      'se llama ',
      'la clave es ',
      'clave ',
      'tipo ',
      'tipo de clave ',
    ];

    for (var filler in fillers) {
      if (cleaned.toLowerCase().startsWith(filler)) {
        cleaned = cleaned.substring(filler.length).trim();
      }
    }

    // Capitalize each word
    if (cleaned.isNotEmpty) {
      cleaned = cleaned
          .split(RegExp(r'\s+'))
          .map((w) => w.isNotEmpty
              ? '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}'
              : w)
          .join(' ');
    }

    return cleaned;
  }

  /// Normalizes text by removing accents/diacritics and converting to lowercase.
  String _normalizeText(String input) {
    var str = input.toLowerCase().trim();
    // Manual mapping for reliability across platforms
    str = str.replaceAll('á', 'a')
             .replaceAll('é', 'e')
             .replaceAll('í', 'i')
             .replaceAll('ó', 'o')
             .replaceAll('ú', 'u')
             .replaceAll('ü', 'u')
             .replaceAll('ñ', 'n');
    return str;
  }

  /// Identifies which field the user wants to correct from their speech.
  CollectionStep? _identifyFieldFromText(String text) {
    final t = text.toLowerCase();
    if (t.contains('salón') || t.contains('salon')) return CollectionStep.salon;
    if (t.contains('motivo')) return CollectionStep.motivo;
    if (t.contains('técnico') || t.contains('tecnico')) return CollectionStep.tecnico;
    if (t.contains('clave') || t.contains('tipo')) return CollectionStep.tipoClave;
    return null;
  }

  /// Validates if the given text exists in the database for the current step.
  /// Returns the canonical value from the database if found, otherwise null.
  Future<String?> _validateWithDatabase(String text, CollectionStep step, bool isFinal) async {
    final t = _normalizeText(text);
    
    // For "tipoClave" we expect a numeric value
    if (step == CollectionStep.tipoClave) {
      final numRegExp = RegExp(r'\b([0-9]+)\b');
      final match = numRegExp.firstMatch(t);
      if (match != null) return match.group(1);
      
      final Map<String, String> numberWords = {
        'uno': '1', 'dos': '2', 'tres': '3', 'cuatro': '4', 'cinco': '5',
        'seis': '6', 'siete': '7', 'ocho': '8', 'nueve': '9', 'diez': '10',
        'once': '11', 'doce': '12', 'trece': '13', 'catorce': '14', 'quince': '15',
        'dieciseis': '16', 'dieciséis': '16', 'veinte': '20'
      };
      
      for (final entry in numberWords.entries) {
        if (RegExp('\\b${entry.key}\\b').hasMatch(t)) return entry.value;
      }
      return null;
    }

    try {
      if (step == CollectionStep.salon) {
        final results = await (_db.select(_db.salones)..where((tbl) => tbl.nombre.like('%$text%'))).get();
        return results.isNotEmpty ? results.first.nombre : null;
      } else if (step == CollectionStep.motivo) {
        final results = await (_db.select(_db.motivos)..where((tbl) => tbl.descripcion.like('%$text%'))).get();
        return results.isNotEmpty ? results.first.descripcion : null;
      } else if (step == CollectionStep.tecnico) {
        final results = await (_db.select(_db.tecnicos)..where((tbl) => tbl.nombre.like('%$text%'))).get();
        return results.isNotEmpty ? results.first.nombre : null;
      }
    } catch (e) {
      debugPrint("Database validation error: $e");
      // Fallback manual checks for Web
      if (step == CollectionStep.salon) {
        final valids = ['Alicante', 'Murcia', 'Cartagena', 'Elche', 'Balaguer'];
        for (final v in valids) { if (t.contains(_normalizeText(v))) return v; }
        return null;
      }
      if (step == CollectionStep.motivo) {
        final valids = ['Recaudación', 'Mantenimiento', 'Avería'];
        for (final v in valids) { if (t.contains(_normalizeText(v))) return v; }
        return null;
      }
      if (step == CollectionStep.tecnico) {
        final valids = ['Fulgencio Nicolás', 'Juan Balsalobre', 'David Sánchez', 'Tomás Fonta'];
        for (final v in valids) { 
          final normalizedV = _normalizeText(v);
          // EAGER matching
          if (t.contains(normalizedV)) return v;
          // FINAL matching
          if (isFinal && normalizedV.contains(t) && t.length >= 3) return v;
        }
        return null;
      }
    }
    
    return null;
  }
}
