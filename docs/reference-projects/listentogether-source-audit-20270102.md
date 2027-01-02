# ListenTogether 第一轮源码对照审计

> 审计日期：2027-01-02
> 参考仓库：OtiXYZ/ListenTogether（main，审计时 HEAD `da1752ff1de4249591b780656452c9454c6d6eec`）
> 绒音仓库：xiaqingyu001/rongyin（main，审计时 HEAD `da08a4e0ba08b10857028bfa352cb02ae2901ea2`）
> 本文只记录已读取源码与文档支持的结论；未进行本地完整构建或真机验证。

## 1. 总体结论

两个项目的技术栈和职责不同，不适合整体代码合并：

- ListenTogether 是以 Next.js/Node 服务、网页播放器和原生移动壳为中心的系统，包含独立账号服务、平台搜索、歌单导入、房间同步和移动端网页资源更新。
- 绒音当前以 Flutter 为主应用，配有 C++ 核心、Web 端和独立 HarmonyOS 原生工程。现有一起听代码主要是领域/传输模型，不等于已经具备可用的网络房间服务。
- 最适合优先吸收的是**设计与协议层经验**：搜索结果标准化、平台错误隔离、歌单导入状态、更新清单安全校验、移动端桥接消息校验。
- 最不适合直接复制的是平台登录凭据处理、平台音源解析/取流和会员增益实现。这些不仅有许可证问题，也可能触及平台授权和用户凭据安全边界。

## 2. 逐项对照

### 2.1 音乐搜索

ListenTogether 候选文件：
- `server/music-search.js`
- `server/music-providers.js`
- `server/search-helpers.js`
- `tests/music-search.test.js`
- `tests/provider-playback-audit.test.js`

已确认的实现特点：
- 搜索服务将不同来源放在 provider 映射中。
- 请求有超时和统一错误处理；部分来源失败可单独呈现。
- README 和源码注释明确区分搜索元数据与播放权限，搜索命中不等于可播放。

绒音现状：
- `app/lib/music/music_home_page.dart` 仍有首页内嵌搜索输入。
- `MusicTrack` 是本地音乐条目模型，尚不是多平台搜索统一结果类型。
- 独立全局搜索页和可调用的多平台搜索服务仍需建设。

建议：
- 借鉴 provider 分层、超时隔离、统一错误状态和“元数据≠播放权限”的数据边界。
- 不复制任何平台接口逆向请求或音源 URL 获取逻辑。
- 在绒音侧独立实现 `MusicSearchProvider` 抽象，先支持本地库和原创内容，后续逐个平台核验合法接口。

### 2.2 账号连接与授权

ListenTogether 候选文件：
- `server/music-account-service.js`
- `server/account-vault.js`
- `server/browser-bridge-keys.js`
- `mobile/shared/netease-bridge.js`
- `mobile/harmony/entry/src/main/ets/bridge/NetEaseBridge.ets`
- Android `NetEaseActivity.java`、`NetEaseGrant.java` 等

已确认的实现特点：
- 账号服务以会话为边界管理第三方平台连接状态。
- 浏览器桥接协议包含版本、请求 ID、过期时间、来源校验和结构校验。
- HarmonyOS 侧桥接代码对消息字段、Cookie 字段和密文封装做了明确校验。
- README 描述了平台专用 WebView 与一次性加密授权流程。

风险与限制：
- 该实现处理第三方账号凭据，不能作为普通网页桥接代码直接搬进绒音。
- 需要重新评估平台条款、密钥轮换、密钥保管、会话隔离、日志脱敏、撤销与删除。
- 任何复制的 AGPL 覆盖代码都要按许可证处理。

建议：
- 只借鉴“请求必须有明确来源、请求 ID、版本、过期时间、字段白名单”的安全原则。
- 绒音优先采用官方 OAuth/SDK/授权能力；若平台没有公开允许的授权方式，标为不支持，而不是读取或搬运 Cookie。
- 账号凭据与会员权益缓存不能写入普通 SharedPreferences 或日志。

### 2.3 会员权益

ListenTogether README 描述了多平台会员状态核对，但同时也描述了房间会员增益和临时音源共享实验。

绒音采用更严格边界：
- 会员状态只能来自官方允许的查询方式。
- 会员状态、单曲播放许可、实际播放结果是三个独立字段。
- 无官方接口时返回 `unsupported` 或 `unknown`，不能猜测。
- 不移植房间成员共享会员音源、Cookie 或短期音源地址的机制。
- 失效时只提供经过核验的官方账号/会员中心跳转。

### 2.4 歌单导入

ListenTogether 候选文件：
- `server/playlist-import-jobs.js`
- `server/kugou-playlist.js`
- `server/kugou-playlist-node.js`
- `public/playlist-import-status.js`
- 对应 `tests/playlist-import-jobs.test.js` 和 provider 测试

绒音现状：
- `app/lib/profile/external_music_sources_page.dart` 目前只校验支持平台域名并在 SharedPreferences 保存 HTTPS URL。
- 页面明确告知用户尚未接入平台解析和授权。
- 这不是账号连接、歌单内容导入或播放能力。

建议：
- 保留当前“只保存链接”的诚实状态提示。
- 后续设计导入任务状态、重复导入去重、曲目顺序和来源 ID；公开歌单解析与登录后个人歌单读取分开实现。
- 不把私密歌单凭据或平台 Cookie 放入分享链接。

### 2.5 一起听

绒音已有：
- `together_listening_session.dart`：两人会话生命周期模型。
- `together_listening_state.dart`：带服务端时间与 revision 的播放快照。
- `together_listening_command.dart`：带 expectedRevision 的命令格式。
- 这些文件注释明确说明它们是领域/传输模型，不建立真实网络连接。

ListenTogether 已有：
- `public/room-client.js`
- `public/room-playback.js`
- `server/room-playback.js`
- `server/room-readiness.js`
- `tests/room-client-sync.test.js`
- `tests/room-playback.test.js`
- `tests/room-readiness.test.js`

建议：
- 绒音现有 revision/服务器时钟思路可以保留。
- 下一步对照房间授权、重连、心跳、队列一致性、冲突处理、弱网恢复与服务端权威状态。
- 不直接将 ListenTogether 的房间实现整体搬入 Flutter；先明确绒音后端实时通信方案和用户身份系统。

### 2.6 版本更新

ListenTogether 候选文件：
- Android `StartupUpdates.java`、`AppUpdates.java`、`WebAssetUpdates.java`
- `deploy/publish-android-update.py`
- `deploy/publish-android-web-update.py`
- 桌面 `desktop-client/updates.cjs`、`desktop-client/updates.test.cjs`

已确认的安全设计：
- 区分原生 APK 与 Web 资源更新。
- 资源清单签名校验、SHA-256、版本/渠道匹配和资源路径限制。
- 下载大小限制、超时、暂存、页面就绪检测和失败回滚。
- 启动检查有超时，更新失败可继续使用当前内置版本。

绒音现状：
- `app/pubspec.yaml` 当前版本字段为 `1.26.1220+115`。
- `update_log_page.dart` 是更新日志展示，不是远程版本检测器。
- 当前主线 workflow 中构建命令对 build-name/build-number 有显式值；需防止它们与 pubspec 版本漂移。
- 本轮未找到已接入的统一远程版本清单与平台更新服务。

建议：
- 先实现跨平台版本清单模型与比较规则。
- 发布渠道按 Android、HarmonyOS、iOS、Web 独立配置。
- Android APK/HarmonyOS HAP 的实际安装更新由各自官方渠道或经过验证的分发流程完成；不能把 ListenTogether Android APK 更新器直接搬到 HarmonyOS。
- Web 静态资源更新与原生 App 版本必须分别管理。
- 强制更新仅用于明确的安全/兼容性门槛，普通更新不阻断用户。

### 2.7 移动端架构

ListenTogether：
- Android 原生 Java WebView 壳，独立媒体服务和网页资源更新。
- HarmonyOS ArkTS/ArkUI 壳，WebView 播放路径和 NetEase bridge。
- README 对 HarmonyOS 的真机、会员实播和锁屏同步状态有明确未验收声明。

绒音：
- Flutter 为主应用；HarmonyOS 需要独立适配和验证。
- 不应因为 ListenTogether 有移动端原生壳，就用其 WebView 壳替换绒音 Flutter 应用。
- 可以对照桥接协议安全性、启动资源就绪、媒体会话和版本渠道处理方式。

## 3. 许可证结论

ListenTogether 根目录 LICENSE 为 AGPL-3.0。当前审计只核实了根许可证文件；尚未逐一审查其全部依赖、嵌入式组件、第三方 API 项目和媒体素材。

因此：
- 本轮没有复制 ListenTogether 源码到绒音。
- 先借鉴架构思想和通用工程原则。
- 如后续复制任何代码，必须记录源文件路径、原始提交、版权声明、修改日期、许可证和依赖来源。
- 必须评估衍生/组合程序的 AGPL 义务、网络服务源代码提供要求和 UI 法律声明。
- 上游作者的口头许可不替代第三方依赖和素材权利核验。

## 4. 优先级与实施顺序

| 优先级 | 工作 | 原因 |
|---|---|---|
| P0 | 统一版本清单数据模型 | 当前没有完整远程版本检测服务，且四端需要分渠道 |
| P0 | 第三方权益状态模型 | 先把 active/expired/unknown/unsupported 等状态定义准确 |
| P1 | Music Provider 抽象 | 为搜索、账号、歌单和权益功能提供统一边界 |
| P1 | 独立搜索页与本地/原创搜索接入 | 先提供无需商业曲库的真实可用搜索 |
| P1 | 歌单导入任务模型 | 把当前 URL 保存升级为可追踪导入 |
| P2 | 一起听网络层 | 先盘点后端身份、实时连接和会话授权，再实现同步 |
| P2 | Android/HarmonyOS 更新分发 | 各自渠道、签名与回滚策略独立验证 |

## 5. 第一批代码落地

在 `integration/listentogether-reference` 已新增不依赖第三方平台的纯 Dart 领域模型：

- `app/lib/services/version_release_manifest.dart`：版本号数值比较、平台/渠道匹配、最低支持版本与强制更新判断、HTTPS 更新目标校验、JSON 清单解析。
- `app/lib/services/third_party_entitlement.dart`：active/expired/notSubscribed/unknown/unsupported/authorizationRequired 状态、检测时间、到期时间和官方页面链接模型；无法检测不会被折算为会员失效。
- `app/test/services/version_release_manifest_test.dart`：覆盖版本比较、更新/强制更新、平台渠道隔离和 URL 校验。
- `app/test/services/third_party_entitlement_test.dart`：覆盖失效/未开通、未知/不支持、序列化和安全链接校验。

这些是领域模型与单元测试源码，**尚未接入真实远程清单、平台会员 API 或更新下载器**。本轮没有移植 ListenTogether 的第三方源代码。

后续步骤：
1. 在可运行 Flutter SDK 的 CI 环境执行 `flutter analyze --fatal-warnings` 和 `flutter test`，确认模型和测试通过。
2. 实现可信版本清单的 HTTPS 拉取、缓存、签名校验和超时回退；按 Android/HarmonyOS/iOS/Web 分平台配置。
3. 实现 Provider adapter 注册机制，并只为拥有官方许可接口的平台接入账号与权益查询。
4. 再接入歌单导入与搜索服务，最后评估实时一起听网络层。

当前不得把模拟数据显示成真实会员状态或真实更新结果。
