# 绒音 Android 实时播放与 HyperOS 超级岛适配

## 目标
播放开始时，由 Android 媒体会话向系统发布真实的歌曲信息和播放状态。HyperOS 3 在系统支持且应用满足条件时，可将媒体通知呈现为超级岛；其他 Android 设备继续使用标准媒体通知和锁屏控件。

## 当前代码基础
- `app/lib/main.dart` 初始化 `JustAudioBackground`。
- `app/tool/patch_android_audio.py` 为生成的 Android 工程配置 `AudioServiceActivity`、媒体播放前台服务、媒体按钮接收器及必要权限。
- `app/lib/music/music_home_page.dart` 在音频源上附带 `MediaItem`，提供歌曲标题等媒体元数据。
- Android CI 会生成平台工程并运行配置脚本、Flutter 静态分析和测试。

## HyperOS 适配原则
- 优先使用 Android 标准 MediaSession / MediaStyle 媒体通知链路，不自行绘制悬浮窗，不申请无必要的悬浮窗权限。
- HyperOS 3 对符合要求的媒体通知自动进行超级岛展示；HyperOS 2 及其他设备按系统能力回退到焦点通知、媒体通知或锁屏控件。
- 只有用户主动开始真实音频/视频播放时才发布媒体通知。
- 媒体通知必须随播放、暂停、切歌和停止同步更新；不得用营销内容冒充播放状态。

## 尚需完成与验证
- 为真实音源补充艺术家、专辑及可用的封面 URI。
- 确认通知中的上一首/下一首操作与应用播放队列一致。
- 在 HyperOS 3 真机验证超级岛展示、锁屏控件、后台播放、切歌与暂停恢复。
- 在非小米 Android 设备验证标准媒体通知回退行为。

## 真实性说明
CI 通过只代表工程配置、静态分析和自动化测试通过，不代表 HyperOS 真机已显示超级岛。超级岛最终展示还受系统版本、设备系统设置和平台规则影响。
