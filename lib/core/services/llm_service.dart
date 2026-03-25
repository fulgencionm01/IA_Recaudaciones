import 'dart:convert';
import 'package:http/http.dart' as http;

class LlmExtractionResult {
  final String? salon;
  final String? motivo;
  final String? tecnico;
  final String? tipoClave;

  LlmExtractionResult({
    this.salon,
    this.motivo,
    this.tecnico,
    this.tipoClave,
  });

  bool get isComplete => salon != null && motivo != null && tecnico != null && tipoClave != null;

  List<String> getMissingFields() {
    List<String> missing = [];
    if (salon == null) missing.add('salón');
    if (motivo == null) missing.add('motivo');
    if (tecnico == null) missing.add('técnico');
    if (tipoClave == null) missing.add('tipo de clave');
    return missing;
  }

  factory LlmExtractionResult.fromJson(Map<String, dynamic> json) {
    return LlmExtractionResult(
      salon: json['salon']?.toString(),
      motivo: json['motivo']?.toString(),
      tecnico: json['tecnico']?.toString(),
      tipoClave: json['tipo_clave']?.toString(),
    );
  }
}

class LlmService {
  final String _foundryEndpoint = 'https://api.foundry.example.com/v1/chat/completions'; // Mock URL for PoC
  final String _apiKey = 'MOCK_API_KEY'; // In production, never hardcode this

  Future<LlmExtractionResult?> analyzeText(String text, LlmExtractionResult? currentContext) async {
    final systemPrompt = '''
Eres un asistente que extrae parámetros de texto hablado.
Debes extraer 4 campos de la petición del usuario: "salon", "motivo", "tecnico", "tipo_clave".
Devuelve ÚNICAMENTE un objeto JSON válido con estas claves.
Si no puedes determinar el valor para un campo a partir del texto y el contexto actual, asigna null a esa clave.

Contexto actual que ya tenemos (úsalo si el texto de ahora no lo menciona pero antes sí lo dijo):
${currentContext != null ? jsonEncode({
      'salon': currentContext.salon,
      'motivo': currentContext.motivo,
      'tecnico': currentContext.tecnico,
      'tipo_clave': currentContext.tipoClave,
    }) : 'Ninguno'}
''';

    try {
      final response = await http.post(
        Uri.parse(_foundryEndpoint),
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': 'gpt-3.5-turbo', // Or whichever model Foundry supports
          'messages': [
            {'role': 'system', 'content': systemPrompt},
            {'role': 'user', 'content': text}
          ],
          'temperature': 0.0, // Low temperature for deterministic extraction
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final content = data['choices'][0]['message']['content'];
        
        // Clean markdown block if the LLM returned it
        String rawJson = content.toString().replaceAll('```json', '').replaceAll('```', '').trim();
        final jsonResult = jsonDecode(rawJson);
        
        return LlmExtractionResult.fromJson(jsonResult);
      } else {
        print("LLM Error: HTTP ${response.statusCode} - ${response.body}");
        return null;
      }
    } catch (e) {
      print("LLM Exception: $e");
      
      // FOR PoC PURPOSES: Let's mock a successful extraction if the HTTP fails
      // so the PoC works even if the Foundry URL doesn't exist.
      return _mockLocalExtractionForPoC(text, currentContext);
    }
  }

  /// MOCK FALLBACK for the PoC to work without a real LLM endpoint
  /// Extracts actual values from the user's speech text instead of inventing them.
  LlmExtractionResult _mockLocalExtractionForPoC(String text, LlmExtractionResult? currentContext) {
    String t = text.toLowerCase();
    
    String? extSalon = currentContext?.salon;
    String? extMotivo = currentContext?.motivo;
    String? extTecnico = currentContext?.tecnico;
    String? extTipoClave = currentContext?.tipoClave;

    // Extract salon - find actual city/salon name mentioned
    final salonKeywords = {
      'murcia': 'Salón Murcia',
      'madrid': 'Salón Madrid',
      'valencia': 'Salón Valencia',
      'alicante': 'Salón Alicante',
      'cartagena': 'Salón Cartagena',
      'barcelona': 'Salón Barcelona',
    };
    for (final entry in salonKeywords.entries) {
      if (t.contains(entry.key)) {
        extSalon ??= entry.value;
        break;
      }
    }

    // Extract motivo - find actual motive mentioned
    final motivoKeywords = {
      'avería': 'Avería',
      'revisión': 'Revisión',
      'revisar': 'Revisión',
      'vacaciones': 'Vacaciones',
      'mantenimiento': 'Mantenimiento',
      'recaudación': 'Recaudación',
      'instalación': 'Instalación',
    };
    for (final entry in motivoKeywords.entries) {
      if (t.contains(entry.key)) {
        extMotivo ??= entry.value;
        break;
      }
    }

    // Extract técnico - try to find the actual name after "técnico" keyword
    if (extTecnico == null && t.contains('técnico')) {
      extTecnico = _extractNameAfterKeyword(text, 'técnico');
    }
    if (extTecnico == null && t.contains('tecnico')) {
      extTecnico = _extractNameAfterKeyword(text, 'tecnico');
    }

    // Extract tipo de clave (looking for numbers)
    final numRegExp = RegExp(r'\b([0-9]+)\b');
    final match = numRegExp.firstMatch(t);
    if (match != null) {
      extTipoClave ??= match.group(0);
    } else {
      final wordToNum = {
        'uno': '1', 'dos': '2', 'tres': '3', 'cuatro': '4', 'cinco': '5',
        'seis': '6', 'siete': '7', 'ocho': '8', 'nueve': '9', 'diez': '10',
        'once': '11', 'doce': '12', 'trece': '13', 'catorce': '14', 'quince': '15',
        'dieciseis': '16', 'dieciséis': '16', 'veinte': '20'
      };
      for (final entry in wordToNum.entries) {
        // match exact word boundary to avoid partial matches
        if (RegExp('\\b${entry.key}\\b').hasMatch(t)) {
          extTipoClave ??= entry.value;
          break;
        }
      }
    }

    return LlmExtractionResult(
      salon: extSalon,
      motivo: extMotivo,
      tecnico: extTecnico,
      tipoClave: extTipoClave,
    );
  }

  /// Tries to extract a person's name after a keyword like "técnico".
  /// E.g. from "el técnico Fulgencio Nicolás" extracts "Fulgencio Nicolás".
  String? _extractNameAfterKeyword(String text, String keyword) {
    final idx = text.toLowerCase().indexOf(keyword.toLowerCase());
    if (idx == -1) return null;

    // Get the text after the keyword
    String after = text.substring(idx + keyword.length).trim();
    
    // Remove common connector words
    final connectors = ['es', 'se llama', 'será', 'es el', 'de'];
    for (final c in connectors) {
      if (after.toLowerCase().startsWith(c)) {
        after = after.substring(c.length).trim();
      }
    }

    // Take capitalized words as the name (up to 3 words)
    final words = after.split(RegExp(r'\s+'));
    List<String> nameWords = [];
    for (final word in words) {
      // Skip empty, short connectors, or punctuation
      final cleaned = word.replaceAll(RegExp(r'[^\w\sáéíóúñÁÉÍÓÚÑ]'), '');
      if (cleaned.isEmpty) break;
      if (nameWords.length >= 3) break;
      // Stop at common sentence words that aren't part of a name
      if (['y', 'el', 'la', 'de', 'del', 'con', 'para', 'por', 'que'].contains(cleaned.toLowerCase()) && nameWords.isNotEmpty) break;
      nameWords.add(cleaned);
    }

    if (nameWords.isEmpty) return null;
    
    // Capitalize each word
    return nameWords.map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : w).join(' ');
  }
}
