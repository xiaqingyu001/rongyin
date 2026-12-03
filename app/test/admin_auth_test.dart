import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rongyin_app/auth/admin_auth_service.dart';

void main() {
  test('does not authenticate locally when server is unconfigured', () async {
    final service = AdminAuthService(client: MockClient((_) async {
      fail('No request should be sent without a configured API URL.');
    }));
    expect(() => service.login('sample-key'),
      throwsA(isA<AdminAuthException>().having((e) => e.message, 'message', contains('尚未部署'))));
  });

  test('accepts only an admin token returned by the server', () async {
    final service = AdminAuthService(apiBaseUrl: 'https://api.rongyin.test', client: MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/auth/admin/login');
      expect(jsonDecode(request.body), {'admin_key': 'test-key'});
      return http.Response(jsonEncode({'access_token': 'session-token', 'role': 'admin'}), 200);
    }));
    expect(await service.login('test-key'), 'session-token');
  });

  test('rejects non-admin server response', () async {
    final service = AdminAuthService(apiBaseUrl: 'https://api.rongyin.test', client: MockClient((_) async =>
      http.Response(jsonEncode({'access_token': 'user-token', 'role': 'user'}), 200)));
    expect(() => service.login('test-key'), throwsA(isA<AdminAuthException>()));
  });

  test('maps invalid key response to a safe message', () async {
    final service = AdminAuthService(apiBaseUrl: 'https://api.rongyin.test', client: MockClient((_) async => http.Response('{}', 401)));
    expect(() => service.login('wrong-key'),
      throwsA(isA<AdminAuthException>().having((e) => e.message, 'message', contains('密钥不正确'))));
  });
}
