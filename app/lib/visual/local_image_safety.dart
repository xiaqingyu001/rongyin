/// Explicit outcomes for on-device background-image checks.
///
/// This is a policy/state model only. It does not classify image pixels or
/// extract text; a real on-device detector must be integrated separately.
enum LocalImageSafetyStatus {
  passed,
  flagged,
  needsReview,
  failed,
}

class LocalImageSafetyResult {
  const LocalImageSafetyResult({
    required this.status,
    this.reasonCode,
  });

  final LocalImageSafetyStatus status;
  final String? reasonCode;

  bool get isPassed => status == LocalImageSafetyStatus.passed;

  /// Explicitly flagged content is always blocked.
  bool get isBlocked =>
      status == LocalImageSafetyStatus.flagged ||
      status == LocalImageSafetyStatus.failed;

  /// Only uncertain-but-successfully-evaluated results can be acknowledged.
  /// A technical failure cannot be bypassed by tapping "I understand".
  bool get requiresAcknowledgement =>
      status == LocalImageSafetyStatus.needsReview;

  bool get canApplyWithoutAcknowledgement => isPassed;

  bool canApply({required bool userAcknowledged}) {
    if (isBlocked) return false;
    if (isPassed) return true;
    return requiresAcknowledgement && userAcknowledged;
  }

  String get title => switch (status) {
        LocalImageSafetyStatus.passed => '图片初步检查完成',
        LocalImageSafetyStatus.flagged => '图片不符合使用规则',
        LocalImageSafetyStatus.needsReview => '图片需要您确认',
        LocalImageSafetyStatus.failed => '图片检测失败',
      };

  String get message => switch (status) {
        LocalImageSafetyStatus.passed =>
          '当前检测未发现可识别的违规信号，但本地检测不能保证图片绝对安全。',
        LocalImageSafetyStatus.flagged =>
          '当前图片检测到疑似明确违规内容，无法将其设置为绒音背景。',
        LocalImageSafetyStatus.needsReview =>
          '当前图片无法确定是否符合绒音 APP 内的规则，请您仔细检查图片内容。',
        LocalImageSafetyStatus.failed =>
          '当前图片检测失败，请用户您注意审核上传的图片是否存在违反绒音APP内的规则。',
      };
}
