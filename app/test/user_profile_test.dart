import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/auth/user_profile.dart';

void main() {
  final createdAt = DateTime.utc(2026, 12, 1, 8);
  final updatedAt = DateTime.utc(2026, 12, 2, 9);

  test('public profile survives JSON round trip', () {
    final original = RongYinUserProfile(
      userId: 'user_123',
      username: 'RongYin_01',
      displayName: '绒音创作者',
      avatarUrl: 'https://cdn.example.test/avatar.png',
      bio: '分享原创音乐。',
      createdAt: createdAt,
      updatedAt: updatedAt,
    );

    final restored = RongYinUserProfile.fromJson(original.toJson());

    expect(restored.userId, original.userId);
    expect(restored.username, original.username);
    expect(restored.displayName, original.displayName);
    expect(restored.avatarUrl, original.avatarUrl);
    expect(restored.bio, original.bio);
    expect(restored.createdAtUtc, createdAt);
    expect(restored.updatedAtUtc, updatedAt);
  });

  test('profile contains no password, email, token, or role fields', () {
    final json = RongYinUserProfile(
      userId: 'u1',
      username: 'user_01',
      displayName: '用户',
      createdAt: createdAt,
      updatedAt: updatedAt,
    ).toJson();

    expect(json.keys, containsAll([
      'user_id', 'username', 'display_name', 'avatar_url',
      'bio', 'created_at', 'updated_at',
    ]));
    expect(json.keys, isNot(contains('password')));
    expect(json.keys, isNot(contains('email')));
    expect(json.keys, isNot(contains('access_token')));
    expect(json.keys, isNot(contains('role')));
  });

  test('rejects invalid usernames and oversized profile text', () {
    expect(
      () => RongYinUserProfile(
        userId: 'u1',
        username: 'bad name',
        displayName: '用户',
        createdAt: createdAt,
        updatedAt: updatedAt,
      ),
      throwsFormatException,
    );
    expect(
      () => RongYinUserProfile(
        userId: 'u1',
        username: 'user_01',
        displayName: '用户',
        bio: ''.padRight(161, '字'),
        createdAt: createdAt,
        updatedAt: updatedAt,
      ),
      throwsFormatException,
    );
  });

  test('rejects non-HTTPS avatar URLs and invalid timestamps', () {
    expect(
      () => RongYinUserProfile(
        userId: 'u1',
        username: 'user_01',
        displayName: '用户',
        avatarUrl: 'http://example.test/avatar.png',
        createdAt: createdAt,
        updatedAt: updatedAt,
      ),
      throwsFormatException,
    );
    expect(
      () => RongYinUserProfile(
        userId: 'u1',
        username: 'user_01',
        displayName: '用户',
        createdAt: updatedAt,
        updatedAt: createdAt,
      ),
      throwsFormatException,
    );
  });

  test('rejects malformed server JSON timestamps', () {
    expect(
      () => RongYinUserProfile.fromJson({
        'user_id': 'u1',
        'username': 'user_01',
        'display_name': '用户',
      }),
      throwsFormatException,
    );
  });
}
