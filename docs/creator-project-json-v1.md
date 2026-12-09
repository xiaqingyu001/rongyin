# 绒音创作工程 JSON 格式

**规范版本：1**  
**适用平台：Web、Android，以及后续鸿蒙/iOS 适配**

## 目标

创作工程文件用于在设备之间手动交换鼓机与 Piano Roll 编排。文件不包含音频文件、账号资料、歌曲库或社区数据。

## JSON 字段

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| `format` | string | `rongyin-creator-project` | 文件类型标识 |
| `formatVersion` | integer | `1` | 文件封装版本 |
| `name` | string | 最长 40 字符 | 工程名称 |
| `schemaVersion` | integer | `1` | 工程数据结构版本 |
| `createdAt` | integer | Unix 毫秒时间戳 | 创建时间 |
| `updatedAt` | integer | Unix 毫秒时间戳 | 最近修改时间 |
| `beat` | boolean[][] | 4 行 × 16 列 | 鼓机音序 |
| `piano` | boolean[][] | 8 行 × 8 列 | Piano Roll 音符 |
| `volumes` | number[] | 4 项，范围 0–1 | 四个鼓机音色音量 |
| `bpm` | number | 60–180 | 鼓机速度 |
| `pianoBpm` | number | 60–180 | Piano Roll 速度 |

### 兼容规则

- `beat` 是规范字段名，与 Android 现有本地工程字段一致。
- Web 端可读取旧工程中的 `pattern` 字段，但新导出文件必须使用 `beat`。
- Android 读取文件时应允许忽略 `format`、`formatVersion`、`name`、`schemaVersion`、`createdAt`、`updatedAt` 等平台不需要的元数据。
- 导入时必须先验证矩阵维度、数值范围和布尔类型，再写入本地存储。
- 导入应创建新工程或先经用户确认，不得静默覆盖现有工程。
- 当前 Web 和 Android 导入端均限制文件大小为 1 MiB。
- Android 当前为单工程本地槽位；导入会替换当前工程，必须先向用户明确提示并取得确认。

## 示例

以下为结构示意，省略了部分矩阵元素：

```json
{
  "format": "rongyin-creator-project",
  "formatVersion": 1,
  "name": "星夜节奏",
  "schemaVersion": 1,
  "createdAt": 1796800000000,
  "updatedAt": 1796800000000,
  "beat": [
    [true, false, false, false, false, false, false, false, true, false, false, false, false, false, false, false],
    [false, false, false, false, true, false, false, false, false, false, false, false, true, false, false, false],
    [true, false, true, false, true, false, true, false, true, false, true, false, true, false, true, false],
    [false, false, false, false, false, false, false, false, false, false, false, false, true, false, false, false]
  ],
  "piano": [
    [true, false, false, false, false, false, false, false],
    [false, false, false, false, false, false, false, false],
    [false, false, true, false, false, false, false, false],
    [false, false, false, false, false, false, false, false],
    [false, false, false, false, true, false, false, false],
    [false, false, false, false, false, false, false, false],
    [false, false, false, false, false, false, true, false],
    [false, false, false, false, false, false, false, false]
  ],
  "volumes": [0.8, 0.5, 0.2, 0.3],
  "bpm": 110,
  "pianoBpm": 110
}
```

## 当前实现状态

- Web（`main`）：本地工程保存、载入、删除，以及 JSON 导入/导出已实现。
- Android（`test/android-beta`）：JSON 导入/导出代码已实现，并已通过当前 CI 构建与测试；文件选择器实际运行、导入导出和跨平台互导仍待真机验证。
- 鸿蒙/iOS：尚未适配。
- 跨设备自动同步：尚未实现。JSON 文件交换不等于云同步。
