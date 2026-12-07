# 绒音纯血鸿蒙原生工程状态

版本：0.1.0-beta.1  
分支：test/harmonyos-beta  
状态：ArkTS/ArkUI 工程骨架与 N-API 源码已提交；尚未完成 DevEco Studio 编译、HAP 生成或真机验收。

## 当前提交内容

- Stage 模型 HarmonyOS 应用目录与 EntryAbility。
- ArkTS + ArkUI 五个主导航页面占位骨架：音乐、社区、活动、创作、我的。
- 应用元数据、资源、页面路由和 SDK 版本配置初稿。
- N-API C++ 桥接层，暴露 play/pause/stop、播放状态和音量控制接口。
- CMake 目标引用仓库根目录的共享 C++ 音频控制状态原型，避免复制一份独立实现。

## C++ 核心的真实能力边界

当前 `native/` 中的 `AudioEngine` 只维护播放状态与音量数值，**不负责真实音频解码、输出、音频焦点或后台播放**。鸿蒙 N-API 代码目前只是尝试把这组状态控制接口暴露给 ArkTS；是否能在目标 HarmonyOS SDK/NDK 下编译、加载和调用，尚未验证。

## 明确未实现

- 真实音乐解码与音频输出、后台媒体控制与音频焦点。
- 本地音乐选择、文件读写和持久化。
- 账号登录、认证、好友、社区 API。
- 歌单、歌词、收藏和播放历史。
- 重力感应、蒙版视差与主题持久化。
- C++ 桥接层的实际编译、加载与运行验证。
- 双折叠、三折叠、悬停态和多窗口适配。
- HAP 签名、发布与设备兼容性测试。

## 下一步验证顺序

1. 使用匹配的 DevEco Studio 与 HarmonyOS SDK 检查工程配置并完成首次构建。
2. 验证 CMake 能否找到共享 C++ 源文件与头文件，并成功链接 N-API。
3. 在 ArkTS 中加载 native module，验证状态控制接口。
4. 在真实设备上验证文件、音频、后台播放、传感器和安全存储。
5. 再扩展完整产品页面、折叠屏和多窗口适配。

## 重要边界

此目录是原生鸿蒙工程起点，不代表已经具备可安装 HAP。Android APK 与 HarmonyOS HAP 是不同平台产物；不得将 APK 改名为 HAP。当前 N-API 桥接和 C++ 控制核心均未经过 HarmonyOS 工具链验证。

## CI 自动检查

已添加 `.github/workflows/harmonyos-beta.yml`：
- 检查 Stage 工程必要文件是否存在。
- 检查 JSON5 配置语法。
- 检查 ArkTS 入口与页面声明。
- 编译并运行仓库可移植 C++ 控制核心的单元冒烟测试。

该 CI 不会编译 ArkTS，也不会生成 HAP。它只验证工程结构、配置语法和共享 C++ 状态核心；鸿蒙 SDK/NDK、N-API 运行时与真机能力仍须在 DevEco Studio 环境验证。
