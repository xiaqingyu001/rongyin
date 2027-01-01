import 'package:material_ui/material_ui.dart';

class _UpdateEntry {
  const _UpdateEntry({
    required this.date,
    required this.title,
    required this.summary,
    required this.details,
    this.tag = '功能',
  });

  final String date;
  final String title;
  final String summary;
  final String details;
  final String tag;
}

// Verified project changes. Keep this list aligned with shipped/tested changes;
// do not list planned work as completed.
const _updateEntries = <_UpdateEntry>[
  _UpdateEntry(
    date: '2027-01-01',
    title: '社区与活动中心桌面布局适配',
    summary: '社区动态流采用居中内容列，活动中心增加宽屏最大宽度约束。',
    details: '社区信息流在 PC 宽屏下居中显示并限制最大内容宽度，避免动态卡片横向过度拉伸；活动中心的搜索、筛选、发现和活动草稿区域统一使用宽屏约束。窄屏仍采用原有紧凑边距。\n\n本次仅调整页面布局，不改变本地动态、评论、活动草稿的数据保存逻辑。自动化构建结果与真实设备验收分开记录。',
    tag: '界面重构',
  ),
  _UpdateEntry(
    date: '2027-01-01',
    title: '音乐首页响应式布局第一阶段',
    summary: '音乐首页搜索、分类导航和内容区域增加桌面宽屏约束，发现卡片在宽屏下改为四列展示。',
    details: '音乐首页的搜索框、分类导航与各分区内容统一限制最大宽度并居中显示，避免 PC 浏览器下内容无限拉伸；音乐发现卡片根据可用宽度在双列与四列之间切换。手机和平板仍保留紧凑布局。\n\n同时修正音乐首页打开原创投稿页时的主题传递，避免子路由脱离当前深浅色主题。本次不改变歌曲导入、播放、收藏、歌单与历史逻辑。自动化构建和浏览器验收以本轮 CI 结果为准。',
    tag: '界面重构',
  ),
  _UpdateEntry(
    date: '2027-01-01',
    title: '创作空间视觉与浅色主题第一阶段',
    summary: '创作空间建立响应式内容画布与更清晰的标题层级；白天模式统一为纯白底和深色文字。',
    details: '本次先完成创作空间页面容器与内容宽度的响应式整理，调整页面标题层级和留白；浅色主题的全局表面色固定为纯白，文字使用稳定的深色前景，避免自定义颜色造成白底低对比度。\n\n本轮是视觉基础改造，不代表音轨编辑器、多轨时间线、素材库和工程管理已全部完成。功能完善与桌面多栏创作布局仍将继续，并需等待 CI 与各平台实测。',
    tag: '界面重构',
  ),
  _UpdateEntry(
    date: '2027-01-01',
    title: '网页端 PC 桌面工作区适配',
    summary: '宽屏增加品牌侧栏、完整五项导航和发布动态入口，内容区改为居中宽屏布局。',
    details: '桌面窗口宽度达到 1200px 时，显示 236px 固定品牌侧栏、扩展式五项导航和发布动态快捷入口；主内容区增加桌面留白并扩展最大宽度。平板和折叠屏仍使用紧凑导航栏，手机继续保留悬浮底部导航。\n\n本次是桌面应用外壳与导航布局适配，不代表音乐、社区等各页面内部的多栏桌面布局已经全部完成。当前仍需等待 Flutter Web 构建和浏览器实际验收。',
    tag: '界面重构',
  ),
  _UpdateEntry(
    date: '2027-01-01',
    title: '2027 全局 UI 重构启动',
    summary: '统一全局主题、顶部工具栏和五项悬浮导航，并开始收敛各主页面的视觉层级。',
    details: '本轮开始建立统一的全局设计语言：统一排版、卡片、按钮、列表项与筛选控件样式；顶部栏采用品牌化标题与统一工具按钮；手机端底部导航采用悬浮液态玻璃样式，同时保留五项导航和社区长按拖动切换。\n\n社区、活动中心与绒宝页面开始移除重复的页面标题区；「我的」页面个人空间入口改为主题渐变卡片。\n\n本轮属于分阶段全局重构的第一批改动，后续仍需继续检查音乐播放界面、消息/动态卡片、活动详情、设置页及不同屏幕尺寸。自动化测试与各平台实机验收状态以实际结果为准。',
    tag: '界面重构',
  ),
  _UpdateEntry(
    date: '2026-12-29',
    title: '双端测试稳定性改进',
    summary: 'Android 测试分支完成自动化测试适配；鸿蒙播放器补充旧实例回调保护。',
    details: 'Android：修正与当前页面结构不一致的歌单和主界面测试，并完成对应 CI 验证。\n\nHarmonyOS：播放器释放旧实例时先解除当前实例引用，并忽略旧播放器迟到的状态回调，降低播放切换时状态串扰的风险。\n\n说明：自动化构建通过不等于已完成所有设备实测。',
    tag: '稳定性',
  ),
  _UpdateEntry(
    date: '2026-12-26',
    title: '公告中心前端加入',
    summary: '「我的」页面新增公告中心入口，支持分类浏览、详情查看和本地已读状态。',
    details: '公告中心前端页面已加入测试版本，包含版本更新、维护通知、活动公告、安全与规则分类，并支持置顶展示、详情阅读和本地已读记录。\n\n当前内容为本地演示数据，公告服务器、管理员发布端和跨设备同步尚未接入。',
    tag: '功能',
  ),
];

class UpdateLogPage extends StatelessWidget {
  const UpdateLogPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('更新日志')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.history_rounded, color: colors.primary, size: 26),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('绒音 · Beat 测试版',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        SizedBox(height: 5),
                        Text('记录已完成的功能调整、体验优化和稳定性修复。测试阶段内容会持续补充。'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final entry in _updateEntries)
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(entry.date,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 12,
                            )),
                        const Spacer(),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(entry.tag),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(entry.title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            )),
                    const SizedBox(height: 6),
                    Text(entry.summary),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          showDragHandle: true,
                          builder: (sheetContext) => SafeArea(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(entry.date,
                                      style: TextStyle(
                                        color: colors.onSurfaceVariant,
                                        fontSize: 12,
                                      )),
                                  const SizedBox(height: 8),
                                  Text(entry.title,
                                      style: Theme.of(sheetContext)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 14),
                                  SelectableText(entry.details,
                                      style: Theme.of(sheetContext)
                                          .textTheme
                                          .bodyLarge
                                          ?.copyWith(height: 1.7)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        child: const Text('查看详情'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            '日志仅记录已合入项目的改动；尚未完成或尚未验证的功能不会标记为已上线。',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
