# 绒音公告与消息已读 API

状态：客户端「普通公告一键已读 / 重要公告单独确认」交互已实现；服务端接口契约已定义。当前仓库尚无普通用户持久化认证与生产数据库，因此这些接口在服务端完成前不得由客户端伪装成已同步。

## 1. 权限边界

- 公告内容、公告等级、目标受众和发布时间只能由服务端管理。
- 客户端不能自行把重要公告降级为普通公告，也不能自行写入服务端已读状态。
- 普通公告可被批量标记已读。
- `important` 和 `critical` 公告必须从批量已读中排除，用户进入详情并主动点击「我已阅读并确认」后，才提交单条确认。
- 个人违规处理通知只对目标用户可见，不得进入全体公告流；处理记录和阅读确认必须单独留痕。
- 公告撤回、过期不能自动写成用户已读。

## 2. 客户端配置

沿用普通用户账号服务的公开 API 地址：

```sh
flutter build apk --dart-define=RONGYIN_API_BASE_URL=https://api.example.com
```

该变量只能是 HTTPS API 地址，不是密钥。普通用户 access token 必须从系统安全存储读取，并通过 `Authorization: Bearer <access_token>` 发送；禁止使用管理员密钥代替普通用户会话。

## 3. 接口

### 获取公告列表

`GET /api/v1/announcements?cursor=<opaque>&limit=20`

响应：

```json
{
  "items": [
    {
      "id": "ann_01",
      "revision": 1,
      "title": "服务器维护通知",
      "summary": "服务将进行维护。",
      "body": "公告正文",
      "category": "maintenance",
      "level": "critical",
      "require_manual_read": true,
      "pinned": true,
      "published_at": "2027-01-02T04:00:00Z",
      "read_at": null
    }
  ],
  "next_cursor": null,
  "unread_count": 1,
  "protected_unread_count": 1
}
```

### 普通消息 / 普通公告批量已读

`POST /api/v1/messages/read-all`

请求：

```json
{
  "include_normal_announcements": true
}
```

服务端必须在数据库事务中，仅更新当前用户可见且尚未读的普通消息及 `level=normal AND require_manual_read=false` 的普通公告。无论客户端传入什么参数，均不得批量更新 `important`、`critical` 或 `require_manual_read=true` 的项目。

响应：

```json
{
  "updated_count": 18,
  "protected_unread_count": 2,
  "unread_count": 2
}
```

接口应幂等；重复请求不会重复创建阅读记录。

### 单条重要公告确认

`POST /api/v1/announcements/{announcementId}/acknowledge`

请求：

```json
{
  "revision": 3
}
```

服务端验证用户受众范围、公告仍有效、revision 匹配，并记录 `user_id`、`announcement_id`、`revision`、`acknowledged_at`。若公告内容实质更新并提升 revision，旧 revision 的确认不能覆盖新版本的确认要求。

### 单条普通消息已读

`POST /api/v1/messages/{messageId}/read`

只允许更新当前用户有权访问的消息；不能通过修改 ID 读取或确认其他用户的消息。

## 4. 数据库资源

建议使用正式关系型数据库，并通过迁移管理以下表：

- `announcements`: id、revision、title、summary、body、category、level、require_manual_read、status、pinned、audience、published_at、expires_at、created_by。
- `user_messages`: id、user_id、type、title、body、resource_type、resource_id、created_at、read_at。
- `announcement_reads`: user_id、announcement_id、revision、acknowledged_at；对三元组建立唯一约束。
- `message_read_events`: user_id、message_id、read_at；对用户和消息建立唯一约束。

重要公告发布、修改等级、修改受众、撤回和强制重新确认均应写入管理审计日志。数据库必须有备份；不能用进程内 Map 或客户端 SharedPreferences 代替服务端权威记录。

## 5. 错误语义

- `401`: 会话失效，客户端引导重新登录。
- `403`: 用户无权查看该公告或消息。
- `404`: 资源不存在或对当前用户不可见。
- `409`: 公告 revision 已更新，刷新详情后重新确认。
- `503`: 服务暂不可用；客户端保留本地状态，不显示同步成功。

## 6. 验收用例

1. 普通消息和普通公告可一键已读。
2. 重要 / 重大公告在批量接口后仍保持未确认。
3. 打开重要公告但不点击确认，状态仍未读。
4. 点击确认后只更新当前用户、当前 revision。
5. 重要公告 revision 更新后重新要求确认。
6. 用户 A 无法读取或确认用户 B 的私有违规通知。
7. 重复批量已读和重复单条确认均幂等。
8. 服务端离线或返回错误时，客户端不显示成功状态。


## 已落地的首阶段接口

当前 `backend/auth-server.mjs` 已实现：

- `GET /api/v1/announcements`：读取已发布且未过期的公告。
- `POST /api/v1/admin/announcements`：管理员 bearer token 发布公告。
- 重要 / 重大公告由服务端自动设置 `require_manual_read=true`。
- 公告数据写入 `RONGYIN_DATA_FILE` 指定的 JSON 文件，默认 `./data/rongyin.json`，并采用临时文件原子替换。

Flutter 公告中心已支持通过 `RONGYIN_API_BASE_URL` 获取服务器公告；构建时使用：

```sh
flutter build apk --dart-define=RONGYIN_API_BASE_URL=https://你的API域名
```

当前公开 Feed 返回 `read_receipts_available=false`。因此客户端会明确提示阅读状态仅保存在本设备，不会假称已完成跨设备同步。普通用户账号认证、个人消息、服务端批量已读和重要公告用户级确认仍待接入真实用户身份与数据库。
