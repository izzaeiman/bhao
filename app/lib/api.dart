import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

/// Set the server when building:  flutter build apk --dart-define=API_URL=https://...
const _configured = String.fromEnvironment('API_URL');

String get apiUrl {
  if (_configured.isNotEmpty) return _configured;
  if (kIsWeb) return ''; // the API serves the website, so the address is the same
  // On the Android emulator, 10.0.2.2 is the computer it runs on.
  return defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:8000'
      : 'http://localhost:8000';
}

/// A message that can be shown to the person as it is.
class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
}

class BhaoApi {
  BhaoApi([http.Client? client]) : _client = client ?? http.Client();
  final http.Client _client;

  Future<Info> info() async => Info(await _send(() => _client.get(Uri.parse('$apiUrl/api/info'))));

  Future<Estimate> estimate(Home home) async => Estimate(
    await _send(
      () => _client.post(
        Uri.parse('$apiUrl/api/estimate'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(home.toJson()),
      ),
    ),
  );

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() request) async {
    final http.Response response;
    try {
      // A free server can take about a minute to wake up.
      response = await request().timeout(const Duration(seconds: 75));
    } on Exception {
      throw const ApiException('The price server did not answer. Check that it is running.');
    }
    if (response.statusCode != 200) {
      throw const ApiException('The price server could not price this home. Try other details.');
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}
