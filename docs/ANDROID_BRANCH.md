# 绒音 Android 分支

分支：`test/android-beta`

## 代码范围
- Flutter 应用主体位于 `app/`，与其他平台共享业务层。
- 共享 C++ 核心位于 `native/`。
- Android 后台音频配置脚本：`app/tool/patch_android_audio.py`。
- Flutter 依赖和 Android 插件配置由 `app/pubspec.yaml` 管理。

## 验证
GitHub Actions 工作流：`.github/workflows/android-beta.yml`。
工作流生成 Android 工程骨架、应用后台音频配置，并运行 Flutter 与 C++ 检查。

## 签名与发布
CI 不生成、不替换、不发布 APK。正式或可覆盖安装的测试包必须使用项目原有且经核验的签名身份。签名未核验前不得要求用户卸载旧版本。
