import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../errors/app_error.dart';

class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceAll(RegExp(r'/+$'), '');

  final http.Client _client;
  final String _baseUrl;
  String? _token;

  String? get token => _token;
  bool get hasToken => _token != null && _token!.isNotEmpty;

  void setToken(String? token) {
    _token = token;
  }

  Map<String, String> _headers({bool json = true}) => {
        if (json) 'Content-Type': 'application/json',
        if (_token != null && _token!.isNotEmpty) 'Authorization': 'Bearer $_token',
      };

  Future<bool> checkHealth() async {
    try {
      final res = await _client
          .get(Uri.parse('$_baseUrl/health'), headers: _headers())
          .timeout(const Duration(seconds: 4));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> getJson(String path) async {
    final res = await _client
        .get(Uri.parse('$_baseUrl$path'), headers: _headers())
        .timeout(AppConfig.networkTimeout);
    return _unwrapJson(res);
  }

  Future<Map<String, dynamic>> postJson(String path, Map<String, dynamic> body) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl$path'),
          headers: _headers(),
          body: jsonEncode(body),
        )
        .timeout(AppConfig.networkTimeout);
    return _unwrapJson(res);
  }

  Future<Map<String, dynamic>> putJson(String path, Map<String, dynamic> body) async {
    final res = await _client
        .put(
          Uri.parse('$_baseUrl$path'),
          headers: _headers(),
          body: jsonEncode(body),
        )
        .timeout(AppConfig.networkTimeout);
    return _unwrapJson(res);
  }

  Future<Map<String, dynamic>> deleteJson(String path) async {
    final res = await _client
        .delete(Uri.parse('$_baseUrl$path'), headers: _headers())
        .timeout(AppConfig.networkTimeout);
    return _unwrapJson(res);
  }

  Future<Uint8List> getBytes(String path) async {
    final res = await _client
        .get(Uri.parse('$_baseUrl$path'), headers: _headers(json: false))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return res.bodyBytes;
    }
    throw AppError('Download failed (${res.statusCode})', code: 'HTTP_${res.statusCode}');
  }

  Future<Uint8List> postMultipartBytes(
    String path, {
    required List<({String field, String fileName, Uint8List bytes})> files,
    Map<String, String> fields = const {},
  }) async {
    final req = http.MultipartRequest('POST', Uri.parse('$_baseUrl$path'));
    if (_token != null && _token!.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer $_token';
    }
    req.fields.addAll(fields);
    for (final f in files) {
      req.files.add(http.MultipartFile.fromBytes(f.field, f.bytes, filename: f.fileName));
    }
    final streamed = await req.send().timeout(const Duration(seconds: 45));
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return res.bodyBytes;
    }
    _throwParsedError(res);
  }

  Future<Map<String, dynamic>> postMultipartJson(
    String path, {
    required List<({String field, String fileName, Uint8List bytes})> files,
    Map<String, String> fields = const {},
  }) async {
    final req = http.MultipartRequest('POST', Uri.parse('$_baseUrl$path'));
    if (_token != null && _token!.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer $_token';
    }
    req.fields.addAll(fields);
    for (final f in files) {
      req.files.add(http.MultipartFile.fromBytes(f.field, f.bytes, filename: f.fileName));
    }
    final streamed = await req.send().timeout(const Duration(seconds: 45));
    final res = await http.Response.fromStream(streamed);
    return _unwrapJson(res);
  }

  Map<String, dynamic> _unwrapJson(http.Response res) {
    Map<String, dynamic> decoded = {};
    if (res.body.isNotEmpty) {
      try {
        decoded = jsonDecode(res.body) as Map<String, dynamic>;
      } catch (_) {}
    }
    if (res.statusCode >= 200 && res.statusCode < 300 && decoded['success'] != false) {
      return decoded;
    }
    _throwParsedError(res, decoded: decoded);
  }

  Never _throwParsedError(http.Response res, {Map<String, dynamic>? decoded}) {
    final map = decoded ??
        (res.body.isNotEmpty
            ? (() {
                try {
                  return jsonDecode(res.body) as Map<String, dynamic>;
                } catch (_) {
                  return <String, dynamic>{};
                }
              })()
            : <String, dynamic>{});
    final message = (map['message'] as String?) ?? 'Request failed (${res.statusCode})';
    final code = (map['errorCode'] as String?) ?? 'HTTP_${res.statusCode}';
    throw AppError(message, code: code);
  }
}
