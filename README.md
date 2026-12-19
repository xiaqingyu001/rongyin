绒音 RongYin

一个专注于 Furry 文化的开源音乐平台与音乐创作工作站。

绒音（RongYin）致力于为 Furry 音乐爱好者、独立音乐人和创作者提供一个集音乐播放、音乐发现、作品管理与音乐制作为一体的平台。

我们希望让每一位喜欢音乐的人，都能在这里发现音乐、创作音乐、分享灵感。

---

项目介绍

绒音是一个以移动端体验为优先的开源音乐项目。

项目计划结合传统音乐平台与数字音乐制作工作站的特点，让用户既能享受音乐，也能亲自制作音乐。

计划功能

1. 音乐平台

- 音乐播放
- 音乐搜索与发现
- 音乐分类与榜单
- 歌单创建与管理
- 音乐收藏与播放历史
- 歌词显示
- 本地音乐导入

2. 音乐创作工作站

- Beat 节奏制作
- Piano Roll 钢琴卷帘
- Sampler 采样器
- Mixer 混音器
- 音轨编辑
- 音效处理
- 音乐工程保存
- 音频导出

3. 移动端体验

- 优先适配 Android 手机浏览器
- 响应式界面
- PWA 安装支持（计划）
- 本地数据保存
- 尽可能减少外部服务依赖

技术方向

项目初期计划采用：

- HTML
- CSS
- JavaScript
- Web Audio API
- IndexedDB
- PWA 技术

项目将优先采用静态网页架构，并计划通过 GitHub Pages 部署。

项目路线图

- 创建 GitHub 开源仓库
- 确定项目名称：绒音
- 确定项目基本定位
- 建立基础项目结构
- 开发音乐平台首页
- 开发基础音乐播放器
- 开发本地音乐管理
- 开发 Beat 制作模块
- 开发音乐创作工作站
- 适配移动端
- 配置 GitHub Pages
- 发布首个可用版本

开源与参与

绒音是一个公开的开源项目。我们欢迎开发者、设计者、音乐爱好者和 Furry 社区成员提出建议、提交修复、分享作品，并在尊重原创和授权的前提下参与建设。

- [共同创作、开源与社区贡献原则](docs/OPEN_SOURCE_AND_COLLABORATION.md)
- [贡献指南](CONTRIBUTING.md)
- [分支与 Pull Request 管理规范](docs/BRANCH_AND_PR_POLICY.md)
- [安全问题报告政策](SECURITY.md)

绒音的构想与开发过程中可以有人类与 AI 协作参与；具体参与范围会如实说明，项目方向、最终审核和发布决定由人类项目负责人负责。

开源许可证

本项目采用 MIT License。

具体使用条件请参阅仓库中的 LICENSE 文件。

---

绒音 RongYin

让音乐被听见，让创意被创造。 🎵# rongyin
一个专注于兽兽的音乐软件


## Local data protection

The local-first backup and disaster-recovery requirements are documented in [docs/LOCAL_DATA_PROTECTION.md](docs/LOCAL_DATA_PROTECTION.md). The encrypted backup service is a foundation only; account-flow integration and independent user-selected File Manager backup are not yet complete.

## 多平台开发路线

- [2026 年末—2027 年 Android、HarmonyOS 与 iOS 阶段规划](docs/PLATFORM_MIGRATION_ROADMAP_2026_2027.md)
