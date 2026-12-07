# 绒音 iOS 分支

分支：`test/ios-beta`

## 代码范围
- Flutter 应用主体位于 `app/`，与其他平台共享业务层。
- 共享 C++ 核心位于 `native/`。
- iOS 权限和后台音频配置脚本：`app/tool/patch_ios_info.py`。
- iOS 工程由 Flutter 工具链生成，平台专属设置在生成后的 Runner 工程中配置。

## 验证
GitHub Actions 工作流：`.github/workflows/ios-beta.yml`。
工作流运行 Flutter 与 C++ 检查，并尝试构建未签名 iOS app。

## 签名与发布
CI 不生成签名 IPA、不处理 Apple Distribution 证书或 provisioning profile。正式发布需由项目持有人管理的 Apple 签名材料完成。
