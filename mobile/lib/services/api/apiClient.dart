// Shared HTTP client: server URL, bearer token, timeouts, error decoding and offline cache fallback
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../config/appConfig.dart';
import '../auth/tokenStore.dart';
import '../storage/localDatabase.dart';

class ApiException implements Exception {
  const ApiException({required this.code, required this.message, this.statusCode, this.isNetwork = false});

  final String code;
  final String message;
  final int? statusCode;
  final bool isNetwork;

  @override
  String toString() => '$code: $message';
}

class CachedResult {
  const CachedResult(this.data, {required this.fromCache});

  final Map<String, dynamic> data;
  final bool fromCache;
}

class Loaded<T> {
  const Loaded(this.value, {required this.fromCache});

  final T value;
  final bool fromCache;
}

class ApiClient {
  ApiClient(this._db, this._tokens);

  static const _serverKey = 'server_url';

  final LocalDatabase _db;
  final TokenStore _tokens;
  final http.Client _http = http.Client();
  String _serverUrl = AppConfig.defaultServerUrl;

  String get serverUrl => _serverUrl;

  Future<void> loadServerUrl() async {
    _serverUrl = await _db.readSetting(_serverKey) ?? AppConfig.defaultServerUrl;
  }

  Future<void> setServerUrl(String value) async {
    _serverUrl = value.trim().replaceAll(RegExp(r'/+$'), '');
    await _db.writeSetting(_serverKey, _serverUrl);
  }

  Uri uri(String path) => Uri.parse('$_serverUrl$path');

  Uri mediaUri(int port, String path) => Uri.parse(_serverUrl).replace(port: port, path: path, query: null);

  Future<String?> readToken() => _tokens.readToken();

  Future<Map<String, String>> headers() async {
    final token = await _tokens.readToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>> get(String path) => _send(() async => _http.get(uri(path), headers: await headers()));

  Future<Map<String, dynamic>> post(String path, Object body) =>
      _send(() async => _http.post(uri(path), headers: await headers(), body: jsonEncode(body)));

  Future<CachedResult> getWithCache(String path) async {
    try {
      final data = await get(path);
      await _db.writeCache(path, data);
      return CachedResult(data, fromCache: false);
    } on ApiException catch (error) {
      if (!error.isNetwork) rethrow;
      final cached = await _db.readCache(path);
      if (cached == null) rethrow;
      return CachedResult(Map<String, dynamic>.from(cached as Map), fromCache: true);
    }
  }

  Future<http.StreamedResponse> openStream(String path) async {
    final request = http.Request('GET', uri(path))..headers.addAll(await headers());
    request.headers['Accept'] = 'text/event-stream';
    return _http.send(request);
  }

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() call) async {
    final http.Response response;
    try {
      response = await call().timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw const ApiException(code: 'NETWORK', message: 'The server did not respond in time.', isNetwork: true);
    } on SocketException {
      throw const ApiException(code: 'NETWORK', message: 'No connection to the server.', isNetwork: true);
    } on http.ClientException {
      throw const ApiException(code: 'NETWORK', message: 'No connection to the server.', isNetwork: true);
    }
    final body = response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) return Map<String, dynamic>.from(body as Map);
    final error = (body is Map && body['error'] is Map) ? body['error'] as Map : const {};
    throw ApiException(
      code: (error['code'] as String?) ?? 'HTTP_${response.statusCode}',
      message: (error['message'] as String?) ?? 'Request failed.',
      statusCode: response.statusCode,
    );
  }
}
