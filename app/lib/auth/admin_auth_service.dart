import 'dart:convert';
import 'package:http/http.dart' as http;

/// The administrator key is verified by the server, never embedded in the app.
class AdminAuthService {
  AdminAuthService({http.Client? client, String? apiBaseUrl})
      : _client = client ?? http.Client(),
        _apiBaseUrl = apiBaseUrl ?? configuredApiBaseUrl;
  static const configuredApiBaseUrl = String.fromEnvironment('RONGYIN_API_BASE_URL');
  final http.Client _client;
  final String _apiBaseUrl;

  Future<String> login(String adminKey) async {
    final base = _apiBaseUrl.trim();
    if (base.isEmpty) {
      throw const AdminAuthException('登录服务尚未部署。当前版本不会在客户端保存或验证管理员密钥。');
    }
    final uri = Uri.tryParse(base);
    if (uri == null || !uri.hasAuthority ||
        (uri.scheme != 'https' &&
            !(uri.scheme == 'http' && (uri.host == 'localhost' || uri.host == '127.0.0.1')))) {
      throw const AdminAuthException('登录服务器地址无效，正式环境必须使用 HTTPS。');
    }
    final response = await _client.post(
      uri.resolve('/api/v1/auth/admin/login'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({'admin_key': adminKey}),
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const AdminAuthException('管理员密钥不正确或当前账号无权登录。');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AdminAuthException('登录服务暂时不可用（${response.statusCode}）。');
    }
    try {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final token = data['access_token'];
      if (token is String && token.isNotEmpty && data['role'] == 'admin') return token;
    } on FormatException {
      // Invalid JSON is handled below.
    } on TypeError {
      // Invalid response shape is handled below.
    }
    throw const AdminAuthException('服务器返回的登录凭据无效。');
  }

  Future<void> logout(String token) async {
    final base = _apiBaseUrl.trim();
    if (base.isEmpty) return;
    final uri = Uri.tryParse(base);
    if (uri == null || !uri.hasAuthority) return;
    try {
      await _client.post(
        uri.resolve('/api/v1/auth/logout'),
        headers: {'authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
    } catch (_) {
      // The local session is still cleared even if the network is unavailable.
    }
  }

  void close() => _client.close();
}

class AdminAuthException implements Exception {
  const AdminAuthException(this.message);
  final String message;
  @override
  String toString() => message;
}
