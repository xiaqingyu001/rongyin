import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/visual/local_image_safety.dart';

void main() {
  group('LocalImageSafetyResult', () {
    test('a passed check can be applied without acknowledgement', () {
      const result = LocalImageSafetyResult(
        status: LocalImageSafetyStatus.passed,
      );

      expect(result.isPassed, isTrue);
      expect(result.isBlocked, isFalse);
      expect(result.canApplyWithoutAcknowledgement, isTrue);
      expect(result.canApply(userAcknowledged: false), isTrue);
    });

    test('flagged content is blocked even if acknowledged', () {
      const result = LocalImageSafetyResult(
        status: LocalImageSafetyStatus.flagged,
      );

      expect(result.isBlocked, isTrue);
      expect(result.requiresAcknowledgement, isFalse);
      expect(result.canApply(userAcknowledged: true), isFalse);
    });

    test('uncertain result requires acknowledgement', () {
      const result = LocalImageSafetyResult(
        status: LocalImageSafetyStatus.needsReview,
      );

      expect(result.isBlocked, isFalse);
      expect(result.requiresAcknowledgement, isTrue);
      expect(result.canApply(userAcknowledged: false), isFalse);
      expect(result.canApply(userAcknowledged: true), isTrue);
      expect(result.isPassed, isFalse);
    });

    test('failed detection is fail-closed even if acknowledged', () {
      const result = LocalImageSafetyResult(
        status: LocalImageSafetyStatus.failed,
      );

      expect(result.isPassed, isFalse);
      expect(result.isBlocked, isTrue);
      expect(result.requiresAcknowledgement, isFalse);
      expect(
        result.message,
        '当前图片检测失败，请用户您注意审核上传的图片是否存在违反绒音APP内的规则。',
      );
      expect(result.canApply(userAcknowledged: false), isFalse);
      expect(result.canApply(userAcknowledged: true), isFalse);
    });
  });
}
