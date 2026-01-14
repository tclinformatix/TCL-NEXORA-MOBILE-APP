import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// ApiService class for making HTTP requests to the API.
class ApiService {
  static final String baseUrl = kReleaseMode ? 'https://api.example.com/api' :
  Platform.isAndroid ? 'http://10.0.2.2:8000/api' : 'http://127.0.0.1:8000/api'; // Replace with actual base URL

  final http.Client _client = http.Client();
  final _storage = const FlutterSecureStorage();

  /// Helper method to get headers for API requests.
  ///
  /// If [requiresAuth] is true, it includes the access token in the headers.
  Future<Map<String, String>> _getHeaders({bool requiresAuth = true}) async {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (requiresAuth) {
      final token = await _storage.read(key: 'access_token');
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  /// Helper method to make a POST request to the API.
  ///
  /// If [requiresAuth] is true, it includes the access token in the headers.
  Future<http.Response> post(String endpoint, Map<String, dynamic> data, {bool requiresAuth = false}) async {
    final headers = await _getHeaders(requiresAuth: requiresAuth);
    try {
      final response = await _client.post(
        Uri.parse('$baseUrl$endpoint'),
        headers: headers,
        body: jsonEncode(data),
      );
      return response;
    } catch (e) {
      rethrow;
    }
  }

  /// Helper method to make a GET request to the API.
  ///
  /// If [requiresAuth] is true, it includes the access token in the headers.
  Future<http.Response> get(String endpoint, {bool requiresAuth = true}) async {
    final headers = await _getHeaders(requiresAuth: requiresAuth);
    try {
      final response = await _client.get(
        Uri.parse('$baseUrl$endpoint'),
        headers: headers,
      );
      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Handle errors and token refreshing logic here later
}
