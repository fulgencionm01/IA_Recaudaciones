import 'package:http/http.dart' as http;
import 'dart:convert';

class ApiService {
  // Define aquí tu URL final
  final String _baseUrl = 'https://api.tu-servidor.com/v1';

  Future<bool> generateKey(Map<String, String> data) async {
    print("Enviando POST a la API con datos: $data");
    
    try {
      // DESCOMENTA este bloque cuando tengas la API real lista
      /*
      final response = await http.post(
        Uri.parse('$_baseUrl/generate-key'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(data),
      );
      return response.statusCode == 200 || response.statusCode == 201;
      */
      
      // Simulación para la demo
      await Future.delayed(const Duration(seconds: 2));
      return true;
    } catch (e) {
      print("Error en la llamada a la API: $e");
      return false;
    }
  }

  Future<bool> sendEmail(String tecnicoName) async {
    print("Enviando email de confirmación a $tecnicoName");
    await Future.delayed(const Duration(seconds: 1));
    return true;
  }
}
