import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/services/third_party_entitlement.dart';

void main() {
  final checkedAt = DateTime.utc(2027, 1, 2, 3);

  test('expired and not-subscribed states can offer the official page', () {
    for (final status in [
      ThirdPartyEntitlementStatus.expired,
      ThirdPartyEntitlementStatus.notSubscribed,
    ]) {
      final entitlement = ThirdPartyEntitlement(
        providerId: 'netease',
        status: status,
        checkedAt: checkedAt,
        officialMembershipUri:
            Uri.parse('https://music.163.com/member'),
      );
      expect(entitlement.shouldOfferOfficialMembershipPage, isTrue);
      expect(entitlement.isConfirmedActive, isFalse);
    }
  });

  test('unknown and unsupported are not treated as expired', () {
    for (final status in [
      ThirdPartyEntitlementStatus.unknown,
      ThirdPartyEntitlementStatus.unsupported,
      ThirdPartyEntitlementStatus.authorizationRequired,
    ]) {
      final entitlement = ThirdPartyEntitlement(
        providerId: 'qqmusic',
        status: status,
        checkedAt: checkedAt,
      );
      expect(entitlement.shouldOfferOfficialMembershipPage, isFalse);
      expect(entitlement.isConfirmedActive, isFalse);
    }
  });

  test('round-trips a confirmed status and official links', () {
    final source = ThirdPartyEntitlement(
      providerId: 'netease',
      displayName: '网易云音乐',
      status: ThirdPartyEntitlementStatus.active,
      checkedAt: checkedAt,
      expiresAt: checkedAt.add(const Duration(days: 30)),
      officialAccountUri: Uri.parse('https://music.163.com/'),
      officialMembershipUri: Uri.parse('https://music.163.com/member'),
    );
    final decoded = ThirdPartyEntitlement.fromJson(source.toJson());
    expect(decoded.status, ThirdPartyEntitlementStatus.active);
    expect(decoded.expiresAt, source.expiresAt);
    expect(decoded.officialMembershipUri, source.officialMembershipUri);
  });

  test('rejects unsafe official destinations', () {
    expect(
      () => ThirdPartyEntitlement(
        providerId: 'netease',
        status: ThirdPartyEntitlementStatus.expired,
        checkedAt: checkedAt,
        officialMembershipUri: Uri.parse('javascript:alert(1)'),
      ),
      throwsArgumentError,
    );
  });

  test('rejects invalid time ranges', () {
    expect(
      () => ThirdPartyEntitlement(
        providerId: 'netease',
        status: ThirdPartyEntitlementStatus.active,
        checkedAt: checkedAt,
        expiresAt: checkedAt.subtract(const Duration(minutes: 1)),
      ),
      throwsArgumentError,
    );
  });
}
