
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config.dart';
import 'auth_service.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiClient {
  static void Function()? onSessionExpired;

  static Future<dynamic> get(String path) {
    return _send('GET', path);
  }

  static Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
  }) {
    return _send('POST', path, body: body);
  }

  static Future<dynamic> delete(
    String path, {
    Map<String, dynamic>? body,
  }) {
    return _send('DELETE', path, body: body);
  }

  static Future<dynamic> put(
    String path, {
    Map<String, dynamic>? body,
  }) {
    return _send('PUT', path, body: body);
  }

  static Future<dynamic> postFile(
    String path, {
    required Uint8List bytes,
    required String filename,
    Map<String, String> fields = const {},
  }) async {
    final token = await AuthService.token();
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'));
    request.headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.fields.addAll(fields);
    request.files.add(http.MultipartFile.fromBytes(
      'file',
      bytes,
      filename: filename,
    ));

    try {
      final streamed = await request.send().timeout(
        const Duration(seconds: 60),
      );
      final response = await http.Response.fromStream(streamed);
      final data = _decode(response);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await _throwForStatus(response, data);
      }
      return data;
    } catch (error) {
      if (error is ApiException) rethrow;
      throw ApiException(
        'Cannot upload the Excel file. Check your internet connection and try again.',
      );
    }
  }

  static Future<Uint8List> getBytes(String path) async {
    final response = await _request('GET', path);

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      await _throwForStatus(response, _decode(response));
    }

    return response.bodyBytes;
  }

  static Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final response = await _request(
      method,
      path,
      body: body,
    );

    final data = _decode(response);

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      await _throwForStatus(response, data);
    }

    return data;
  }

  static Future<http.Response> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = await AuthService.token();

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null)
        'Authorization': 'Bearer $token',
    };

    final uri = Uri.parse('$baseUrl$path');

    try {
      final encodedBody = jsonEncode(body ?? {});
      final request = switch (method) {
        'GET' => http.get(uri, headers: headers),
        'PUT' => http.put(uri, headers: headers, body: encodedBody),
        'DELETE' => http.delete(uri, headers: headers, body: encodedBody),
        _ => http.post(uri, headers: headers, body: encodedBody),
      };

      return await request.timeout(
        const Duration(seconds: 60),
      );
    } catch (_) {
      throw ApiException(
        'Cannot reach server. Check your internet connection and try again.',
      );
    }
  }

  static dynamic _decode(http.Response response) {
    if (response.body.isEmpty) {
      return null;
    }

    try {
      return jsonDecode(response.body);
    } catch (_) {
      return null;
    }
  }

  static Future<Never> _throwForStatus(
    http.Response response,
    dynamic data,
  ) async {
    final serverMessage = data is Map
        ? (data['error'] ?? data['message'])?.toString()
        : null;
    final details = data is Map && data['details'] is List
        ? (data['details'] as List).map((item) => item.toString()).join('\n')
        : null;
    final message = details == null || details.isEmpty
        ? serverMessage
        : '${serverMessage ?? 'Invalid file'}\n$details';

    if (response.statusCode == 401) {
      await AuthService.logout();
      onSessionExpired?.call();

      throw ApiException(
        'Session expired. Please log in again.',
        statusCode: 401,
      );
    }

    if (response.statusCode == 403) {
      throw ApiException(
        message ?? 'You do not have permission to do this.',
        statusCode: 403,
      );
    }

    throw ApiException(
      message ?? 'Server error (${response.statusCode})',
      statusCode: response.statusCode,
    );
  }
}
