import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Exception representing a structured API error returned by the backend.
class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

/// Token & network client handling JSON, multipart uploads, and binary exports.
class ApiClient {
  final http.Client _httpClient;
  String baseUrl;
  String? _accessToken;
  String? _refreshToken;
  Future<bool> Function()? onRefreshToken;

  ApiClient({
    required this.baseUrl,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  void setTokens({String? accessToken, String? refreshToken}) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;

  Map<String, String> _headers({bool jsonBody = true}) {
    final headers = <String, String>{};
    if (jsonBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (_accessToken != null && _accessToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, String>? queryParams]) {
    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final uri = Uri.parse('$normalizedBase$path');
    if (queryParams != null && queryParams.isNotEmpty) {
      return uri.replace(queryParameters: queryParams);
    }
    return uri;
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParams,
    bool retryOn401 = true,
  }) async {
    final response = await _send(
      () => _httpClient
          .get(_uri(path, queryParams), headers: _headers(jsonBody: false))
          .timeout(const Duration(seconds: 60)),
      retryOn401: retryOn401,
    );
    return _decodeJson(response);
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    bool retryOn401 = true,
  }) async {
    final response = await _send(
      () => _httpClient
          .post(
            _uri(path),
            headers: _headers(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(const Duration(seconds: 180)),
      retryOn401: retryOn401,
    );
    return _decodeJson(response);
  }

  Future<dynamic> put(
    String path, {
    Map<String, dynamic>? body,
    bool retryOn401 = true,
  }) async {
    final response = await _send(
      () => _httpClient
          .put(
            _uri(path),
            headers: _headers(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(const Duration(seconds: 60)),
      retryOn401: retryOn401,
    );
    return _decodeJson(response);
  }

  Future<void> delete(String path, {bool retryOn401 = true}) async {
    final response = await _send(
      () => _httpClient
          .delete(_uri(path), headers: _headers(jsonBody: false))
          .timeout(const Duration(seconds: 60)),
      retryOn401: retryOn401,
    );
    if (response.statusCode >= 400) {
      throw _buildException(response);
    }
  }

  Future<dynamic> uploadFile(
    String path, {
    required String filename,
    required Uint8List bytes,
    Map<String, String>? fields,
  }) async {
    Future<http.Response> sendMultipart() async {
      final request = http.MultipartRequest('POST', _uri(path));
      if (_accessToken != null && _accessToken!.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $_accessToken';
      }
      if (fields != null) {
        request.fields.addAll(fields);
      }
      request.files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );
      final streamed = await _httpClient
          .send(request)
          .timeout(const Duration(seconds: 120));
      return http.Response.fromStream(streamed);
    }

    final response = await _send(sendMultipart, retryOn401: true);
    return _decodeJson(response);
  }

  Future<Uint8List> postBytes(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final response = await _send(
      () => _httpClient
          .post(
            _uri(path),
            headers: _headers(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(const Duration(seconds: 90)),
      retryOn401: true,
    );
    if (response.statusCode >= 400) {
      throw _buildException(response);
    }
    return response.bodyBytes;
  }

  Future<http.Response> _send(
    Future<http.Response> Function() requestFn, {
    required bool retryOn401,
  }) async {
    try {
      var response = await requestFn();
      if (response.statusCode == 401 &&
          retryOn401 &&
          onRefreshToken != null &&
          _refreshToken != null) {
        final refreshed = await onRefreshToken!();
        if (refreshed) {
          response = await requestFn();
        }
      }
      return response;
    } on TimeoutException {
      throw const ApiException(
        408,
        'The request timed out. The backend may still be loading NLP models.',
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(0, 'Unable to reach backend at $baseUrl ($e).');
    }
  }

  dynamic _decodeJson(http.Response response) {
    if (response.statusCode >= 400) {
      throw _buildException(response);
    }
    if (response.body.isEmpty) {
      return null;
    }
    return jsonDecode(response.body);
  }

  ApiException _buildException(http.Response response) {
    String detail = 'Request failed with status ${response.statusCode}.';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded['detail'] != null) {
        detail = decoded['detail'].toString();
      }
    } catch (_) {
      if (response.body.isNotEmpty) {
        detail = response.body;
      }
    }
    return ApiException(response.statusCode, detail);
  }
}
