import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'user_profile.dart';

/// Ordinary-user authentication client. It is deliberately separate from
/// AdminAuthService and never accepts or stores an authorization role.
class UserAuthService {
  UserAuthService({
    http.Client? client,
    FlutterSecureStorage? secureStorage,
    String? apiBaseUrl,
  })  : _client = client ?? http.Client(),
        _storage = secureStorage ?? const FlutterSecureStorage(),
        _apiBaseUrl = apiBaseUrl ?? configuredApiBaseUrl;

  static const configuredApiBaseUrl =
      String.fromEnvironment('RONGYIN_API_BASE_URL');

  static const _accessTokenKey = 'rongyin.user.access_token';
  static const _refreshTokenKey = 'rongyin.user.refresh_token';

  final http.Client _client;
  final FlutterSecureStorage _storage;
  final String _apiBaseUrl;

  Uri _endpoint(String path) {
    final base = _apiBaseUrl.trim();
    if (base.isEmpty) {
      throw const UserAuthException('普通用户账号服务尚未部署，请先以游客身份体验。');
    }
    final parsed = Uri.tryParse(base);
    if (parsed == null ||
        !parsed.hasAuthority ||
        parsed.userInfo.isNotEmpty ||
        (parsed.scheme != 'https' &&
            !(parsed.scheme == 'http' &&
                (parsed.host == 'localhost' || parsed.host == '127.0.0.1')))) {
      throw const UserAuthException('账号服务器地址无效，正式环境必须使用 HTTPS。');
    }
    return parsed.resolve(path);
  }

  Future<RongYinUserProfile> register({
    required String username,
    required String displayName,
    required String password,
  }) async {
    final data = await _post('/api/v1/auth/register', {
      'username': username.trim(),
      'display_name': displayName.trim(),
      'password': password,
    });
    return _acceptSession(data);
  }

  Future<RongYinUserProfile> login({
    required String identifier,
    required String password,
  }) async {
    final data = await _post('/api/v1/auth/login', {
      'identifier': identifier.trim(),
      'password': password,
    });
    return _acceptSession(data);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, Object?> body,
  ) async {
    try {
      final response = await _client
          .post(
            _endpoint(path),
            headers: const {'content-type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
      return _decodeResponse(response);
    } on UserAuthException {
      rethrow;
    } catch (_) {
      throw const UserAuthException('暂时无法连接绒音账号服务，请稍后再试。');
    }
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw const UserAuthException('账号服务器返回了无法识别的数据。');
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }
    final error = data['error'];
    if (response.statusCode == 401) {
      throw const UserAuthException('账号或密码不正确。');
    }
    if (response.statusCode == 409) {
      throw const UserAuthException('用户名已被使用，请换一个用户名。');
    }
    if (response.statusCode == 429) {
      throw const UserAuthException('操作过于频繁，请稍后再试。');
    }
    if (response.statusCode == 404) {
      throw const UserAuthException('普通用户账号服务尚未开放。');
    }
    throw UserAuthException(
      error is String ? '账号服务暂时不可用（$error）。' : '账号服务暂时不可用（${response.statusCode}）。',
    );
  }

  Future<RongYinUserProfile> _acceptSession(
    Map<String, dynamic> data,
  ) async {
    try {
      final accessToken = data['access_token'];
      final refreshToken = data['refresh_token'];
      final user = data['user'];
      if (accessToken is! String ||
          accessToken.isEmpty ||
          refreshToken is! String ||
          refreshToken.isEmpty ||
          user is! Map<String, dynamic>) {
        throw const FormatException('Missing session fields');
      }
      final profile = RongYinUserProfile.fromJson(user);
      await _storage.write(key: _accessTokenKey, value: accessToken);
      await _storage.write(key: _refreshTokenKey, value: refreshToken);
      return profile;
    } catch (_) {
      await _clearSession();
      throw const UserAuthException('服务器返回的账号资料或会话凭据无效。');
    }
  }

  Future<RongYinUserProfile?> restoreProfile() async {
    final token = await _storage.read(key: _accessTokenKey);
    if (token == null || token.isEmpty) return null;
    try {
      var response = await _fetchCurrentUser(token);
      if (response.statusCode == 401) {
        final refreshedToken = await _refreshSession();
        if (refreshedToken == null) {
          await _clearSession();
          return null;
        }
        response = await _fetchCurrentUser(refreshedToken);
      }
      final data = _decodeResponse(response);
      final user = data['user'];
      if (user is! Map<String, dynamic>) {
        throw const UserAuthException('服务器返回的个人资料格式无效。');
      }
      return RongYinUserProfile.fromJson(user);
    } on UserAuthException {
      rethrow;
    } catch (_) {
      throw const UserAuthException('暂时无法恢复账号资料，请检查网络连接。');
    }
  }

  Future<http.Response> _fetchCurrentUser(String token) => _client
      .get(
        _endpoint('/api/v1/users/me'),
        headers: {'authorization': 'Bearer $token'},
      )
      .timeout(const Duration(seconds: 12));

  Future<String?> _refreshSession() async {
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    if (refreshToken == null || refreshToken.isEmpty) return null;
    final response = await _client
        .post(
          _endpoint('/api/v1/auth/refresh'),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode({'refresh_token': refreshToken}),
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode == 401) return null;
    final data = _decodeResponse(response);
    final accessToken = data['access_token'];
    final nextRefreshToken = data['refresh_token'];
    if (accessToken is! String ||
        accessToken.isEmpty ||
        nextRefreshToken is! String ||
        nextRefreshToken.isEmpty) {
      throw const UserAuthException('服务器返回的刷新凭据无效。');
    }
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: nextRefreshToken);
    return accessToken;
  }

  Future<void> logout() async {
    final token = await _storage.read(key: _accessTokenKey);
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    if (token != null && token.isNotEmpty) {
      try {
        await _client
            .post(
              _endpoint('/api/v1/auth/logout'),
              headers: {
                'authorization': 'Bearer $token',
                'content-type': 'application/json',
              },
              body: jsonEncode({'refresh_token': refreshToken}),
            )
            .timeout(const Duration(seconds: 8));
      } catch (_) {
        // Local credentials are cleared even if the server cannot be reached.
      }
    }
    await _clearSession();
  }

  Future<void> _clearSession() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }

  void close() => _client.close();
}

class UserAuthException implements Exception {
  const UserAuthException(this.message);
  final String message;

  @override
  String toString() => message;
}
