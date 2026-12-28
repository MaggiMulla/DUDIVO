import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class EchoApiService {
  EchoApiService._();

  static final EchoApiService instance = EchoApiService._();

  static const String _baseUrl =
      'https://us-central1-dudivo.cloudfunctions.net/publicLinks';

  final http.Client _client = http.Client();

  Uri _uri(String endpoint) => Uri.parse('$_baseUrl/$endpoint');

  Future<Map<String, dynamic>> getState() async {
    return _request('GET', 'echo-state');
  }

  Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, dynamic> body,
  ) {
    return _request('POST', endpoint, body: body);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String endpoint, {
    Map<String, dynamic>? body,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sign in to use Echo connections.');
    }

    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw StateError('Could not verify your DUDIVO account.');
    }

    final headers = <String, String>{
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
      if (body != null) 'Content-Type': 'application/json',
    };

    final uri = _uri(endpoint);
    final response = method == 'GET'
        ? await _client
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 15))
        : await _client
              .post(
                uri,
                headers: headers,
                body: jsonEncode(body ?? const <String, dynamic>{}),
              )
              .timeout(const Duration(seconds: 15));

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map ? decoded['error']?.toString() : null;
      throw Exception(
        message?.isNotEmpty == true
            ? message
            : 'The Echo service could not complete the request.',
      );
    }

    if (decoded is! Map) {
      throw const FormatException(
        'Invalid response from the DUDIVO Echo service.',
      );
    }

    return Map<String, dynamic>.from(decoded);
  }
}
