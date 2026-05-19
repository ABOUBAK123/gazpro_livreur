import 'dart:convert';
import 'package:http/http.dart' as http;
import 'constants.dart';

class ApiService {
  static Future<Map<String, dynamic>> get(String path) async {
    try {
      final res = await http.get(Uri.parse('$kBaseUrl$path'))
          .timeout(const Duration(seconds: 15));
      return _handle(res);
    } on Exception catch (e) {
      throw Exception(_friendlyError(e));
    }
  }

  static Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) async {
    try {
      final res = await http.patch(
        Uri.parse('$kBaseUrl$path'),
        headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 15));
      return _handle(res);
    } on Exception catch (e) {
      throw Exception(_friendlyError(e));
    }
  }

  static Map<String, dynamic> _handle(http.Response res) {
    final data = jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    final msg = data['message'] ?? data['error'] ?? 'Erreur serveur ${res.statusCode}';
    throw Exception(msg);
  }

  static String _friendlyError(Exception e) {
    final msg = e.toString().toLowerCase();
    if (msg.contains('socketexception') || msg.contains('host lookup') || msg.contains('failed host')) {
      return 'Impossible de joindre le serveur. Vérifiez votre connexion.';
    }
    if (msg.contains('timeout')) return 'Le serveur met trop de temps à répondre.';
    return e.toString().replaceFirst('Exception: ', '');
  }
}
