import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// A request that did not succeed, with a sentence fit to show.
class ApiException implements Exception {
  /// 0 when the server was never reached.
  final int status;
  final String message;

  const ApiException(this.status, this.message);

  bool get offline => status == 0;
  bool get signedOut => status == 401;

  @override
  String toString() => message;
}

class Api {
  final String baseUrl;
  final http.Client _client;

  /// Set after sign-in, cleared at sign-out.
  String? token;

  Api(this.baseUrl, {http.Client? client}) : _client = client ?? http.Client();

  Future<Map<String, dynamic>> get(String path) => _send('GET', path);
  Future<Map<String, dynamic>> post(String path, [Object? body]) =>
      _send('POST', path, body);
  Future<Map<String, dynamic>> put(String path, Object body) =>
      _send('PUT', path, body);
  Future<Map<String, dynamic>> patch(String path, Object body) =>
      _send('PATCH', path, body);
  Future<Map<String, dynamic>> delete(String path, [Object? body]) =>
      _send('DELETE', path, body);

  /// Sends a file; the server knows its type from what is in it.
  Future<void> upload(String path, String name, Uint8List bytes) async {
    final request = http.MultipartRequest('POST', _uri(path))
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: name));
    _json(await _run(request, const Duration(minutes: 3)));
  }

  Future<Uint8List> download(String path) async {
    final response = await _run(
      http.Request('GET', _uri(path)),
      const Duration(minutes: 2),
    );
    if (response.statusCode != 200) _json(response);
    return response.bodyBytes;
  }

  Uri _uri(String path) {
    if (baseUrl.isEmpty) {
      throw const ApiException(0, 'অ্যাপে সার্ভারের ঠিকানা বসানো নেই।');
    }
    return Uri.parse('$baseUrl/api/v1/$path');
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, [
    Object? body,
  ]) async {
    final request = http.Request(method, _uri(path));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    return _json(await _run(request, const Duration(seconds: 20)));
  }

  Future<http.Response> _run(http.BaseRequest request, Duration wait) async {
    request.headers['Accept'] = 'application/json';
    if (token case final t?) request.headers['Authorization'] = 'Bearer $t';
    try {
      return await http.Response.fromStream(
        await _client.send(request).timeout(wait),
      ).timeout(wait * 2);
    } on TimeoutException {
      throw const ApiException(
        0,
        'সার্ভার সাড়া দিচ্ছে না। একটু পরে চেষ্টা করুন।',
      );
    } on Exception {
      // Each platform has its own for a connection that failed.
      throw const ApiException(
        0,
        'সার্ভারে যাওয়া যাচ্ছে না। ইন্টারনেট দেখুন।',
      );
    }
  }

  static Map<String, dynamic> _json(http.Response response) {
    Object? json;
    try {
      json = response.bodyBytes.isEmpty
          ? const <String, dynamic>{}
          : jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      json = null;
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (json is Map<String, dynamic>) return json;
      throw const ApiException(0, 'সার্ভার থেকে ভুল উত্তর এসেছে।');
    }
    throw ApiException(
      response.statusCode,
      _message(response.statusCode, json),
    );
  }

  static String _message(int status, Object? json) {
    if (json is Map) {
      final errors = json['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) return '${first.first}';
      }
      // The PIN lock's own sentence says how long to wait.
      final message = '${json['message'] ?? ''}';
      if (status == 429 && message.contains('মিনিট')) return message;
    }
    return switch (status) {
      401 => 'আবার লগইন করুন।',
      403 => 'এটি করার অনুমতি আপনার নেই।',
      404 => 'আর পাওয়া যাচ্ছে না।',
      409 => 'আপনার বৃক্ষ বদলে গেছে।',
      429 => 'একটু পরে আবার চেষ্টা করুন।',
      _ => 'সার্ভারে সমস্যা হয়েছে। একটু পরে চেষ্টা করুন।',
    };
  }
}
