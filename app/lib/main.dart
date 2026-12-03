import 'package:material_ui/material_ui.dart';

void main() => runApp(const RongYinApp());

class RongYinApp extends StatelessWidget {
  const RongYinApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF9BBCFF);
    return MaterialApp(
      title: '绒音 RongYin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF050609),
      ),
      home: const RongYinShell(),
    );
  }
}

class RongYinShell extends StatefulWidget {
  const RongYinShell({super.key});

  @override
  State<RongYinShell> createState() => _RongYinShellState();
}

class _RongYinShellState extends State<RongYinShell> {
  int selectedIndex = 0;

  static const titles = ['绒音 RongYin', 'Furry 社区', '创作工作站', '我的'];
  static const pages = <Widget>[
    MusicHomePage(),
    FeaturePage(
      icon: Icons.pets,
      title: 'Furry 社区',
      description: '动态、评论、好友与兽设展示将在这里逐步迁移。',
    ),
    FeaturePage(
      icon: Icons.graphic_eq,
      title: '创作工作站',
      description: '鼓机、Piano Roll、采样器和混音器将逐步接入 C++ 音频核心。',
    ),
    FeaturePage(
      icon: Icons.account_circle_outlined,
      title: '我的',
      description: '账号、等级、成就、认证与个人资料将在这里逐步迁移。',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(titles[selectedIndex])),
      body: IndexedStack(index: selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => setState(() => selectedIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.music_note), label: '音乐'),
          NavigationDestination(icon: Icon(Icons.pets), label: '社区'),
          NavigationDestination(icon: Icon(Icons.graphic_eq), label: '创作'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: '我的'),
        ],
      ),
    );
  }
}

class MusicHomePage extends StatelessWidget {
  const MusicHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: const [
        SizedBox(height: 12),
        Icon(Icons.pets, size: 54),
        SizedBox(height: 14),
        Text(
          '让音乐，自由生长。',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 8),
        Text(
          'RongYin 跨平台工程骨架已启动。现有 Web 版本保持独立运行，功能会在验证后逐步迁移。',
          textAlign: TextAlign.center,
        ),
        SizedBox(height: 22),
        Card(
          child: Padding(
            padding: EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('第一阶段：安全搭建底座', style: TextStyle(fontWeight: FontWeight.bold)),
                SizedBox(height: 8),
                Text('Flutter 负责跨平台界面；C++ 核心先建立可测试的接口；真正的音频设备接入将在后续实现。'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class FeaturePage extends StatelessWidget {
  const FeaturePage({
    required this.icon,
    required this.title,
    required this.description,
    super.key,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52),
            const SizedBox(height: 14),
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(description, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
