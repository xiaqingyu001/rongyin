enum ThirdPartyEntitlementStatus {
  active,
  expired,
  notSubscribed,
  unknown,
  unsupported,
  authorizationRequired,
}

class ThirdPartyEntitlement {
  ThirdPartyEntitlement({
    required this.providerId,
    required this.status,
    required this.checkedAt,
    this.displayName,
    this.expiresAt,
    this.officialAccountUri,
    this.officialMembershipUri,
    this.statusMessage,
  }) {
    if (providerId.trim().isEmpty ||
        !RegExp(r'^[a-z0-9][a-z0-9_-]{0,39}$').hasMatch(providerId)) {
      throw ArgumentError.value(providerId, 'providerId');
    }
    if (displayName != null && displayName!.trim().isEmpty) {
      throw ArgumentError.value(displayName, 'displayName');
    }
    if (expiresAt != null && expiresAt!.isBefore(checkedAt)) {
      throw ArgumentError('expiresAt cannot precede checkedAt.');
    }
    _validateOfficialUri(officialAccountUri, 'officialAccountUri');
    _validateOfficialUri(officialMembershipUri, 'officialMembershipUri');
  }

  final String providerId;
  final String? displayName;
  final ThirdPartyEntitlementStatus status;
  final DateTime checkedAt;
  final DateTime? expiresAt;
  final Uri? officialAccountUri;
  final Uri? officialMembershipUri;
  final String? statusMessage;

  bool get isConfirmedActive => status == ThirdPartyEntitlementStatus.active;

  bool get shouldOfferOfficialMembershipPage =>
      status == ThirdPartyEntitlementStatus.expired ||
      status == ThirdPartyEntitlementStatus.notSubscribed;

  Map<String, Object?> toJson() => {
        'providerId': providerId,
        if (displayName != null) 'displayName': displayName,
        'status': status.name,
        'checkedAt': checkedAt.toUtc().toIso8601String(),
        if (expiresAt != null) 'expiresAt': expiresAt!.toUtc().toIso8601String(),
        if (officialAccountUri != null)
          'officialAccountUrl': officialAccountUri.toString(),
        if (officialMembershipUri != null)
          'officialMembershipUrl': officialMembershipUri.toString(),
        if (statusMessage != null) 'statusMessage': statusMessage,
      };

  factory ThirdPartyEntitlement.fromJson(Map<String, dynamic> json) {
    final providerId = json['providerId'];
    final statusName = json['status'];
    final checkedAtText = json['checkedAt'];
    final expiresAtText = json['expiresAt'];
    final displayName = json['displayName'];
    final accountUrl = json['officialAccountUrl'];
    final membershipUrl = json['officialMembershipUrl'];
    final message = json['statusMessage'];
    if (providerId is! String ||
        statusName is! String ||
        checkedAtText is! String ||
        (expiresAtText != null && expiresAtText is! String) ||
        (displayName != null && displayName is! String) ||
        (accountUrl != null && accountUrl is! String) ||
        (membershipUrl != null && membershipUrl is! String) ||
        (message != null && message is! String)) {
      throw const FormatException('Invalid third-party entitlement fields.');
    }

    final status = ThirdPartyEntitlementStatus.values.where(
      (value) => value.name == statusName,
    );
    final checkedAt = DateTime.tryParse(checkedAtText);
    final expiresAt = expiresAtText == null
        ? null
        : DateTime.tryParse(expiresAtText as String);
    if (status.isEmpty || checkedAt == null ||
        (expiresAtText != null && expiresAt == null)) {
      throw const FormatException('Invalid entitlement status or timestamp.');
    }

    Uri? parseOfficialUrl(Object? value, String field) {
      if (value == null) return null;
      final uri = Uri.tryParse(value as String);
      _validateOfficialUri(uri, field);
      return uri;
    }

    try {
      return ThirdPartyEntitlement(
        providerId: providerId,
        displayName: displayName as String?,
        status: status.single,
        checkedAt: checkedAt,
        expiresAt: expiresAt,
        officialAccountUri: parseOfficialUrl(accountUrl, 'officialAccountUrl'),
        officialMembershipUri:
            parseOfficialUrl(membershipUrl, 'officialMembershipUrl'),
        statusMessage: message as String?,
      );
    } on ArgumentError catch (error) {
      throw FormatException('Invalid entitlement: $error');
    }
  }

  static void _validateOfficialUri(Uri? uri, String field) {
    if (uri == null) return;
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort) {
      throw ArgumentError.value(uri, field, 'must be a valid HTTPS URL');
    }
  }
}
