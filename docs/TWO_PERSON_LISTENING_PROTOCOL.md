# 双人共听实时协议规范（MVP）

状态：接口契约草案；尚未接入真实服务器。  
适用范围：绒音 Android 客户端与未来服务端之间的双人共听会话控制。本文不规定具体云厂商。

## 1. 设计边界

- 一个会话恰好由发起者和受邀者两名不同账号组成；创建时可暂时只有发起者，受邀者加入后才进入 active。
- 服务端是会话成员关系、会话生命周期和播放状态的唯一权威来源。
- 客户端命令是请求，不是事实。客户端不得在服务端确认前把命令显示为已同步成功。
- 每次成功改变权威状态，服务端递增 revision，并向两名成员广播同一份状态快照。
- 不传输本地音频文件，不代理或录制商业音乐声音。trackId 必须指向双方均有权访问的同一合法音源。
- 本规范不包含位置坐标。距离展示是独立、可选功能，不属于共听 MVP 的必要条件。

## 2. 会话生命周期

状态枚举：

- waiting：已创建，等待第二名成员加入。
- active：两名成员均已加入，可以同步播放。
- ended：任一成员结束会话，或会话被服务端终止。
- expired：等待加入超时或长期无人活动而过期。

允许的转换：

| 当前状态 | 事件 | 新状态 |
|---|---|---|
| waiting | 邀请对象成功加入 | active |
| waiting | 发起者取消或邀请超时 | ended / expired |
| active | 任一成员主动结束 | ended |
| active | 成员短暂断线 | active（成员保留） |
| active | 成员恢复连接 | active |
| active | 超过恢复宽限期仍未恢复 | ended |

断线不应立即结束会话。MVP 可先采用服务端配置的恢复宽限期，具体时长由部署配置决定，不写死在客户端。

## 3. HTTP API 契约

所有接口均要求 HTTPS 和有效访问令牌。服务端从令牌识别调用者，不信任客户端传入的 callerUserId。

### 创建会话

`POST /v1/listening-sessions`

请求：
```json
{
  "inviteeUserId": "user-b",
  "clientRequestId": "uuid"
}
```

成功响应：
```json
{
  "sessionId": "session-id",
  "status": "waiting",
  "expiresAt": "2026-12-17T14:00:00Z"
}
```

约束：
- inviteeUserId 必须与当前用户不同。
- 发起者与受邀者必须满足产品规定的互相邀请/隐私关系。
- clientRequestId 用于幂等，重复提交不得创建多个有效会话。

### 接受邀请

`POST /v1/listening-sessions/{sessionId}/accept`

请求：
```json
{ "clientRequestId": "uuid" }
```

成功响应返回完整权威快照。只有被邀请账号可以接受；不能通过猜测 sessionId 加入。

### 获取会话快照

`GET /v1/listening-sessions/{sessionId}`

返回成员身份、会话状态和播放快照。只有当前会话成员可读取。

### 结束会话

`POST /v1/listening-sessions/{sessionId}/end`

请求：
```json
{ "clientRequestId": "uuid" }
```

任一成员均可结束。重复请求应幂等。

## 4. WebSocket 控制通道

建议连接：

`wss://<service-host>/v1/listening-sessions/{sessionId}/stream`

握手必须携带短期访问凭证；服务端校验调用者是该会话成员。禁止把长期刷新令牌放进 URL、日志或分析事件。

客户端发送的消息采用统一信封：

```json
{
  "type": "playback.command",
  "requestId": "uuid",
  "sessionId": "session-id",
  "expectedRevision": 12,
  "payload": {
    "action": "selectTrack",
    "trackId": "authorized-track-id"
  }
}
```

MVP 支持的 action：

- selectTrack：选择新曲目；要求 trackId 在授权目录中，且双方均可播放。
- play：从当前权威位置继续播放。
- pause：暂停并固定当前播放位置。
- seek：请求跳转到非负位置；服务端检查曲目时长和策略。
- heartbeat：保活，不改变 revision。

服务端成功响应：

```json
{
  "type": "playback.snapshot",
  "sessionId": "session-id",
  "revision": 13,
  "serverTimestampMs": 1797516000000,
  "payload": {
    "trackId": "authorized-track-id",
    "isPlaying": true,
    "positionMs": 42000,
    "participantIds": ["user-a", "user-b"]
  }
}
```

服务端拒绝响应：

```json
{
  "type": "command.rejected",
  "requestId": "uuid",
  "code": "STALE_REVISION",
  "currentRevision": 13
}
```

服务端也可以主动发送：

- session.snapshot：连接建立或恢复时发送完整会话与播放快照。
- session.member_changed：成员连接状态变化；不暴露 IP 或精确网络信息。
- session.ended：会话结束。
- playback.snapshot：权威播放状态变化。
- server.error：结构化错误码，不发送内部堆栈。

## 5. 并发与幂等规则

- 每个会话的命令必须由服务端串行裁决。
- 成功改变播放状态的命令必须使 revision 严格递增。
- 同时操作时，以服务端实际受理顺序为准；两个客户端最终都收敛到服务端广播的最新快照。
- expectedRevision 与当前 revision 不一致时，服务端返回 STALE_REVISION 和当前 revision。客户端先应用最新快照，再由用户重新发起操作；MVP 不自动重放可能产生意外结果的切歌/seek 命令。
- requestId 在同一用户、会话范围内幂等；重复请求返回原结果，不重复执行。
- 旧 revision、重复快照不得覆盖客户端已应用的新状态。
- 服务端时间戳是播放位置估算基准；客户端设备墙上时钟不能作为权威时钟。

## 6. 曲目与授权

trackId 不是文件路径，也不是任意 URL。它是服务端曲目目录中的稳定标识。

目录条目至少需要：
- trackId
- title / artist（展示字段）
- durationMs
- sourceProvider
- playbackEntitlement（服务端可验证的播放授权状态）
- availability（当前用户和会话成员是否均可播放）

客户端仅在服务端确认双方都能访问曲目后才提交 selectTrack。任一方无权播放时，服务端拒绝并返回明确错误码，例如 TRACK_NOT_AVAILABLE_FOR_BOTH。

本地文件共听只有在未来明确实现“双方各自持有同一文件且不上传、不转发”的校验流程后才能支持；不纳入首个在线 MVP。

## 7. 安全、隐私与滥用防护

- 每个 API 和 WebSocket 消息均校验会话成员身份与权限。
- 会话 ID 使用不可预测随机值；ID 不等于访问凭证。
- 邀请需要被邀请者明确接受；提供拒绝、屏蔽和举报入口。
- 对创建会话、发送邀请、命令频率和文字消息设置服务端限流。
- 文字消息做长度限制、内容安全处理和必要的滥用举报能力。
- 日志不得记录访问令牌、完整音频内容、精确位置或不必要的个人信息。
- 会话结束后按明确的数据保留策略清理临时状态；必要审计记录最小化保存。
- 断线重连使用短期会话凭证并重新校验成员身份，不凭客户端缓存恢复权限。

## 8. 客户端恢复流程

1. WebSocket 断开后，客户端将状态标记为 reconnecting，不假装仍实时同步。
2. 使用指数退避重连，并设置最大重试间隔。
3. 连接恢复后先请求/接收 session.snapshot。
4. 若会话已 ended/expired，清理在线态并回到独立播放。
5. 若仍 active，应用服务端快照，再订阅后续事件。
6. 客户端只接受同一 sessionId 且 revision 更高的快照。
7. 快照应用后，播放器依据 serverTimestampMs 重新估算播放位置；只在偏差超过校准阈值时 seek。

## 9. MVP 验收

- 只有被邀请的第二名账号能加入；第三名账号永远无法加入。
- 未授权用户不能读取、控制或结束他人的会话。
- 两名成员收到相同 revision 和播放状态。
- 并发切歌/暂停/seek 后，两端最终收敛到服务端最终快照。
- 重复 requestId 不会重复执行。
- 断线恢复先收到完整快照，再继续增量事件。
- 任何一方结束后，另一方回到独立播放，不影响本地收藏和歌单。
- 无双方共同播放权限的曲目无法进入会话。
- 日志和客户端 UI 不泄露访问令牌、精确位置或本地文件路径。

## 10. 尚待产品决策

以下事项在服务端选型和隐私政策评审时确定，不在客户端自行猜测：
- 账号服务及好友/邀请关系的最终来源。
- 服务端部署区域、数据跨境和数据保留策略。
- 受授权音乐目录的提供方与商业许可。
- 断线恢复宽限期、邀请有效期、限流阈值。
- 文字消息是否持久化、保存期限与删除规则。
- 语音 TURN 服务的部署、成本和滥用防护。
