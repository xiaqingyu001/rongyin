# 绒音 RongYin

一个专注于 Furry 文化的开源音乐平台与音乐创作工作站。

绒音致力于为 Furry 音乐爱好者、独立音乐人和创作者提供集音乐播放、音乐发现、作品管理与音乐制作于一体的平台。

## 正式应用与技术架构

绒音从产品规划上就是 Android、iOS、HarmonyOS NEXT、Web 四端并行项目。Web 是额外的浏览器入口，不是其他客户端的母版。

- Android / iOS / Web 主工程：`app/`（Flutter）
- HarmonyOS NEXT 原生工程：当前保留在 `test/harmonyos-beta` 分支，使用 ArkTS / ArkUI；尚待与主分支同步
- 音频与可移植原生能力：`native/`（C/C++）
- 服务端：`backend/`
- 网页正式构建产物：`app/build/web`
- GitHub Pages：仅允许由 `.github/workflows/deploy-pages.yml` 通过 GitHub Actions 构建并发布
- 四端职责、共享边界与验收标准：见 [四端架构基线](docs/FOUR_PLATFORM_ARCHITECTURE.md)

**不要在仓库根目录添加或恢复独立 HTML/CSS/JavaScript 网页入口。** 仓库根目录不是 Pages 发布目录；网页端必须从 Flutter 主工程构建。GitHub 仓库 Settings → Pages → Build and deployment → Source 应设置为 **GitHub Actions**。

## 产品方向

### 音乐平台
- 音乐播放、搜索与发现
- 音乐分类与榜单
- 歌单创建与管理
- 音乐收藏与播放历史
- 歌词显示与本地音乐导入

### 音乐创作工作站
- Beat 节奏制作
- Piano Roll 钢琴卷帘
- Sampler 采样器
- Mixer 混音器
- 音轨编辑、音效处理、工程保存与音频导出

## 开源与参与

绒音是一个公开的开源项目。欢迎开发者、设计者、音乐爱好者和 Furry 社区成员提出建议、提交修复、分享作品，并在尊重原创和授权的前提下参与建设。

- [共同创作、开源与社区贡献原则](docs/OPEN_SOURCE_AND_COLLABORATION.md)
- [贡献指南](CONTRIBUTING.md)

绒音的构想与开发过程中可以有人类与 AI 协作参与；具体参与范围会如实说明。项目方向、最终审核和发布决定由人类项目负责人负责。

## 开源许可证

本项目采用 MIT License。具体使用条件请参阅仓库中的 [LICENSE](LICENSE)。

---

绒音 RongYin —— 让音乐被听见，让创意被创造。 🎵
