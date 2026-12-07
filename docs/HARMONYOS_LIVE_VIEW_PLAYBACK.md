# 绒音 HarmonyOS 实时播放与实况窗适配

## 目标
先建立真正的鸿蒙原生音频播放与系统播控，再评估可申请的实时活动展示能力。鸿蒙实现必须使用 HarmonyOS 原生 API，不移植 Android 通知代码。

## 必须先完成的基础层
1. 使用 Media Kit 的 AVPlayer 实现真实音频解码、播放、暂停、跳转和释放。
2. 接入 AVSession Kit，让系统统一管理媒体会话并向系统播控界面发布当前歌曲和播放状态。
3. 按官方要求申请并启动音乐播放对应的长时任务，保证后台/熄屏播放不被系统错误中断。
4. 将播放状态、歌曲元数据和播放队列作为单一数据源，供应用 UI 与系统播控共同使用。

## 实况窗 / 胶囊的边界
- Live View Kit 提供 startLiveView、updateLiveView、stopLiveView，可呈现系统实况窗和状态栏胶囊。
- 实况窗不是任意悬浮窗。其场景准入、应用权益和事件类型受平台管理；不能自行编造一个未公开支持的音乐事件，也不能在未获得对应权益时宣称已经接入。
- 在获得平台明确支持/授权前，先完成 AVSession 系统媒体播控；若设备和应用资格允许，再增加 Live View 展示。
- 如果 Live View 不适用于当前音乐播放场景，则采用 AVSession 系统媒体播控与经平台允许的动态卡片能力，不伪装成实况窗。

## 当前仓库状态（2026-12-07）
- 新增 `entry/src/main/ets/service/RongYinAudioService.ets`：接入 AudioViewPicker、文件描述符、AVPlayer、AVSession 播控事件，以及 AUDIO_PLAYBACK 长时任务申请/取消。
- `entry/src/main/ets/pages/Index.ets` 的音乐页已接入本地选歌、播放、暂停和停止按钮；本地选择的音频只在设备端播放，不会自动上传。
- `entry/src/main/module.json5` 已声明 `ohos.permission.KEEP_BACKGROUND_RUNNING` 和 `audioPlayback` 后台模式。
- 旧的 `native/src/rongyin_audio_engine.cpp` 仍只维护播放状态和音量，不输出真实音频；本轮真实音频输出由 ArkTS Media Kit AVPlayer 承担。
- 目前属于代码接入阶段。GitHub CI 只做结构检查和可移植 C++ 测试，不等同于 HarmonyOS SDK 编译或真机播放验证；尚不能宣称后台播放已经在设备上验收通过。

## 验收要求
- DevEco Studio / HarmonyOS SDK 实际编译。
- 真机播放、暂停、切歌、锁屏、后台运行及系统媒体控件验证。
- 确认实况窗权益、事件准入与目标系统版本后，再验证胶囊和锁屏展示。
