import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'activity/activity_center_page.dart';
import 'auth/admin_auth_service.dart';
import 'auth/login_page.dart';
import 'auth/user_auth_page.dart';
import 'community/community_page.dart';
import 'community/community_submission_page.dart';
import 'music/music_home_page.dart';
import 'music/video_audio_import_page.dart';
import 'profile/my_page.dart';
import 'rongbao/rongbao_page.dart';
import 'visual/rongyin_background.dart';
import 'visual/visual_settings_controller.dart';
import 'visual/visual_settings_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.rongyin.audio',
      androidNotificationChannelName: '绒音音乐播放',
      androidNotificationOngoing: true,
    );
  }
  runApp(const RongYinApp());
}

class RongYinApp extends StatefulWidget {
  const RongYinApp({this.authenticate, this.previewMode, super.key});

  final AdminAuthenticator? authenticate;
  final bool? previewMode;

  @override
  State<RongYinApp> createState() => _RongYinAppState();
}

class _RongYinAppState extends State<RongYinApp> {
  late final VisualSettingsController settings;
  late final AdminAuthService _authService;
  late final Future<void> _boot;
  String? _adminAccessToken;

  @override
  void initState() {
    super.initState();
    settings = VisualSettingsController();
    _authService = AdminAuthService();
    _boot = _prepareApp();
  }

  Future<void> _prepareApp() async {
    // The web app opens directly without a branded splash animation.
    // Keep the existing short branded opening only on native platforms.
    if (kIsWeb) {
      await settings.load();
      return;
    }
    await Future.wait<void>([
      settings.load(),
      Future<void>.delayed(const Duration(milliseconds: 1400)),
    ]);
  }

  @override
  void dispose() {
    settings.dispose();
    _authService.close();
    super.dispose();
  }

  Future<void> _logout() async {
    final token = _adminAccessToken;
    setState(() => _adminAccessToken = null);
    if (token != null) await _authService.logout(token);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        final light = settings.themeMode == 'light';
        return MaterialApp(
          title: '绒音',
          debugShowCheckedModeBanner: false,
          theme: _buildRongYinTheme(settings: settings, light: light),
          home: FutureBuilder<void>(
            future: _boot,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                if (kIsWeb) {
                  return ColoredBox(
                    color: settings.surfaceColor,
                    child: const SizedBox.expand(),
                  );
                }
                return const RongYinSplashPage();
              }
              // The app opens in guest experience mode. Admin authentication
              // must never block music, community, calendar, creator or profile
              // browsing. A separate admin entry will be added inside "我的".
              return RongYinShell(
                settings: settings,
                onLogout: _logout,
                previewMode: true,
              );
            },
          ),
        );
      },
    );
  }
}

ThemeData _buildRongYinTheme({required VisualSettingsController settings, required bool light}) {
  const white = Color(0xFFFFFFFF);
  const black = Color(0xFF000000);
  final surface = settings.surfaceColor;
  final foreground = settings.textColor;
  final accent = settings.primaryColor;
  final onAccent = accent.computeLuminance() > 0.45 ? black : white;
  final outline = light ? const Color(0xFFE5E5E5) : const Color(0xFF303030);
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: light ? Brightness.light : Brightness.dark,
  ).copyWith(
    primary: accent,
    onPrimary: onAccent,
    secondary: accent,
    onSecondary: onAccent,
    surface: surface,
    onSurface: foreground,
    surfaceContainerLowest: surface,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: surface,
    surfaceContainerHighest: surface,
    outline: outline,
    surfaceTint: Colors.transparent,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: light ? Brightness.light : Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: surface,
    canvasColor: surface,
    cardColor: surface.withValues(alpha: settings.cardOpacity),
    dividerColor: outline,
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: foreground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: surface.withValues(alpha: settings.cardOpacity),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: outline.withValues(alpha: 0.62), width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    textTheme: ThemeData(
      brightness: light ? Brightness.light : Brightness.dark,
      useMaterial3: true,
    ).textTheme.copyWith(
      headlineLarge: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.8),
      headlineMedium: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.55),
      headlineSmall: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.35),
      titleLarge: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.2),
      titleMedium: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      bodyLarge: const TextStyle(fontSize: 15, height: 1.45),
      bodyMedium: const TextStyle(fontSize: 13.5, height: 1.4),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.05),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        side: BorderSide(color: outline.withValues(alpha: 0.8)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface.withValues(alpha: 0.62),
      selectedColor: accent.withValues(alpha: light ? 0.14 : 0.24),
      side: BorderSide(color: outline.withValues(alpha: 0.6)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      labelStyle: TextStyle(color: foreground, fontSize: 12, fontWeight: FontWeight.w600),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      minVerticalPadding: 8,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface.withValues(alpha: settings.cardOpacity),
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface.withValues(alpha: settings.playerOpacity),
      surfaceTintColor: Colors.transparent,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface.withValues(alpha: settings.navigationOpacity),
      surfaceTintColor: Colors.transparent,
      indicatorColor: accent.withValues(alpha: light ? 0.12 : 0.28),
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(color: foreground, fontWeight: FontWeight.w600),
      ),
      iconTheme: WidgetStatePropertyAll(IconThemeData(color: foreground)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      labelStyle: TextStyle(color: foreground.withValues(alpha: 0.72)),
      hintStyle: TextStyle(color: foreground.withValues(alpha: 0.48)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accent, width: 1.6),
      ),
    ),
    dividerTheme: DividerThemeData(color: outline, thickness: 1),
    // Keep Flutter's platform-native typography and system font fallback.
    // Do not bundle or force a font family: Android, iOS and Web should use
    // the fonts available on the user's own platform.
  );
}

class RongYinSplashPage extends StatefulWidget {
  const RongYinSplashPage({super.key});

  @override
  State<RongYinSplashPage> createState() => _RongYinSplashPageState();
}

class _RongYinSplashPageState extends State<RongYinSplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080B2B),
      body: SizedBox.expand(
        child: FadeTransition(
          opacity: CurvedAnimation(
            parent: _entrance,
            curve: Curves.easeOutCubic,
          ),
          child: ScaleTransition(
            scale: Tween<double>(begin: 1.045, end: 1.0).animate(
              CurvedAnimation(
                parent: _entrance,
                curve: Curves.easeOutCubic,
              ),
            ),
            child: Image.asset(
              'assets/branding/Image_1796301832534_707.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),
        ),
      ),
    );
  }
}


class RongYinMark extends StatelessWidget {
  const RongYinMark({this.size = 54, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.29),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF243D68), Color(0xFF55416F)],
        ),
        border: Border.all(color: const Color(0xFF9BBCFF).withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF789BDF).withValues(alpha: 0.24),
            blurRadius: size * 0.34,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(size * 0.29),
            child: Image.asset(
              'assets/branding/Image_1796301832534_707.jpg',
              width: size,
              height: size,
              fit: BoxFit.cover,
            ),
          ),
        ],
      ),
    );
  }
}

class RongYinShell extends StatefulWidget {
  const RongYinShell({required this.settings, required this.onLogout, this.previewMode = false, this.onExitPreview, super.key});

  final VisualSettingsController settings;
  final VoidCallback onLogout;
  final bool previewMode;
  final VoidCallback? onExitPreview;

  @override
  State<RongYinShell> createState() => _RongYinShellState();
}

class _RongYinShellState extends State<RongYinShell> {
  int selectedIndex = 0;
  bool _showAccountPage = false;
  late final PageController _pageController = PageController(initialPage: selectedIndex);

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  static const titles = ['绒音', 'Furry 社区', '绒宝', '活动中心', '我的'];
  List<Widget> get pages => <Widget>[
    MusicHomePage(
      settings: widget.settings,
      onRequestCommunity: () => _onDestinationSelected(1),
    ),
    CommunityPage(settings: widget.settings),
    const RongbaoPage(),
    const ActivityCenterPage(),
    MyPage(settings: widget.settings, onOpenAccount: _openAccountPage),
  ];

  void _onDestinationSelected(int index) {
    if (index < 0 || index >= pages.length) return;
    setState(() => selectedIndex = index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _onPageChanged(int index) {
    if (!mounted) return;
    setState(() => selectedIndex = index);
  }

  Future<void> _openCommunityComposePage() async {
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CommunityComposePage()),
    );
    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已加入待联网提交队列；当前尚未上传服务器，也未公开展示。')),
      );
    }
  }

  void _openAccountPage() {
    setState(() => _showAccountPage = true);
  }

  void _closeAccountPage() {
    setState(() => _showAccountPage = false);
  }

  void _openVisualSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VisualSettingsPage(settings: widget.settings),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_showAccountPage,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _showAccountPage) {
          _closeAccountPage();
        }
      },
      child: Stack(
      children: [
        Positioned.fill(child: RongYinBackground(settings: widget.settings)),
        LayoutBuilder(
          builder: (context, constraints) {
            // Use window width rather than device model: foldables and freeform
            // windows can change size while the app remains running.
            final useNavigationRail = constraints.maxWidth >= 840;
            // A desktop window gets a persistent, labeled workspace sidebar.
            // Narrow windows and phones keep the compact navigation patterns.
            final useExtendedSidebar = constraints.maxWidth >= 1200;
            final destinations = const [
              NavigationDestination(icon: Icon(Icons.music_note), label: '音乐'),
              NavigationDestination(icon: Icon(Icons.pets), label: '社区'),
              NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), label: '绒宝'),
              NavigationDestination(icon: Icon(Icons.event_available_outlined), label: '活动'),
              NavigationDestination(icon: Icon(Icons.person_outline), label: '我的'),
            ];
            return Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                toolbarHeight: 72,
                titleSpacing: 16,
                title: Row(
                  children: [
                    if (selectedIndex == 0) ...[
                      const RongYinMark(size: 38),
                      const SizedBox(width: 11),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            titles[selectedIndex],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.35),
                          ),
                          if (selectedIndex == 0)
                            Text('让热爱持续发声',
                              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                  ],
                ),
                backgroundColor: Colors.transparent,
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: _ShellActionButton(
                      tooltip: '视频转歌曲',
                      icon: Icons.video_file_outlined,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const VideoAudioImportPage()),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: _ShellActionButton(
                      tooltip: '外观与效果',
                      icon: Icons.tune_rounded,
                      onPressed: _openVisualSettings,
                    ),
                  ),
                ],
              ),
              body: Row(
                children: [
                  if (useNavigationRail) ...[
                    if (useExtendedSidebar)
                      Container(
                        width: 236,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.58),
                          border: Border(
                            right: BorderSide(
                              color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.18),
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(22, 22, 18, 18),
                              child: Row(
                                children: [
                                  const RongYinMark(size: 42),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '绒音',
                                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.4,
                                              ),
                                        ),
                                        Text(
                                          'RONGYIN DESKTOP',
                                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                                                letterSpacing: 1.1,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Divider(
                              height: 1,
                              color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.18),
                            ),
                            Expanded(
                              child: NavigationRail(
                                extended: true,
                                minExtendedWidth: 216,
                                backgroundColor: Colors.transparent,
                                selectedIndex: selectedIndex,
                                onDestinationSelected: _onDestinationSelected,
                                labelType: NavigationRailLabelType.none,
                                groupAlignment: -0.72,
                                destinations: [
                                  for (final destination in destinations)
                                    NavigationRailDestination(
                                      icon: destination.icon,
                                      label: Text(destination.label),
                                    ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: _openCommunityComposePage,
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  label: const Text('发布动态'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      NavigationRail(
                        selectedIndex: selectedIndex,
                        onDestinationSelected: _onDestinationSelected,
                        labelType: NavigationRailLabelType.all,
                        destinations: [
                          for (final destination in destinations)
                            NavigationRailDestination(
                              icon: destination.icon,
                              label: Text(destination.label),
                            ),
                        ],
                      ),
                    if (!useExtendedSidebar) const VerticalDivider(width: 1),
                  ],
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: useExtendedSidebar ? 1600 : 1440,
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: useExtendedSidebar ? 28 : 0,
                            vertical: useExtendedSidebar ? 18 : 0,
                          ),
                          child: PageView(
                            controller: _pageController,
                            onPageChanged: _onPageChanged,
                            children: [
                              for (final page in pages)
                                _KeepAlivePage(child: page),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: useNavigationRail
                  ? null
                  : _DraggableNavigationBar(
                      selectedIndex: selectedIndex,
                      destinations: destinations,
                      onDestinationSelected: _onDestinationSelected,
                      onCompose: _openCommunityComposePage,
                    ),
            );
          },
        ),
        // Keep the shell and music subtree mounted while the account view is open.
        if (_showAccountPage)
          Positioned.fill(
            child: UserAuthPage(
              onClose: _closeAccountPage,
            ),
          ),
      ],
      ),
    );
  }
}

class _ShellActionButton extends StatelessWidget {
  const _ShellActionButton({required this.tooltip, required this.icon, required this.onPressed});
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.surface.withValues(alpha: 0.58),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.18)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onPressed,
          child: SizedBox(width: 42, height: 42, child: Icon(icon, size: 20)),
        ),
      ),
    );
  }
}

class _DraggableNavigationBar extends StatefulWidget {
  const _DraggableNavigationBar({
    required this.selectedIndex,
    required this.destinations,
    required this.onDestinationSelected,
    required this.onCompose,
  });

  final int selectedIndex;
  final List<NavigationDestination> destinations;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onCompose;

  @override
  State<_DraggableNavigationBar> createState() => _DraggableNavigationBarState();
}

class _DraggableNavigationBarState extends State<_DraggableNavigationBar> {
  int? _dragTarget;
  bool _dragging = false;
  double _barWidth = 0;

  int? _indexAt(Offset position) {
    if (_barWidth <= 0 || position.dx < 0 || position.dx >= _barWidth ||
        position.dy < 0 || position.dy > 82) {
      return null;
    }
    final index = (position.dx / (_barWidth / widget.destinations.length)).floor();
    return index.clamp(0, widget.destinations.length - 1).toInt();
  }

  void _startDrag(LongPressStartDetails details) {
    setState(() {
      _dragging = true;
      _dragTarget = _indexAt(details.localPosition);
    });
  }

  void _moveDrag(LongPressMoveUpdateDetails details) {
    final next = _indexAt(details.localPosition);
    if (next != _dragTarget) {
      setState(() => _dragTarget = next);
    }
  }

  void _endDrag(LongPressEndDetails details) {
    final target = _indexAt(details.localPosition);
    setState(() {
      _dragging = false;
      _dragTarget = null;
    });
    if (target != null) widget.onDestinationSelected(target);
  }

  void _cancelDrag() {
    if (!_dragging) return;
    setState(() {
      _dragging = false;
      _dragTarget = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          _barWidth = constraints.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPressStart: _startDrag,
            onLongPressMoveUpdate: _moveDrag,
            onLongPressEnd: _endDrag,
            onLongPressCancel: _cancelDrag,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(27),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: Container(
                  height: 76,
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(27),
                    border: Border.all(color: scheme.outline.withValues(alpha: 0.22)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.20 : 0.07),
                        blurRadius: 28,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      for (var index = 0; index < widget.destinations.length; index++)
                        Expanded(
                          child: _NavigationDragItem(
                            destination: widget.selectedIndex == 1 && index == 1
                                ? const NavigationDestination(icon: Icon(Icons.add_rounded), label: '发布')
                                : widget.destinations[index],
                            selected: widget.selectedIndex == index,
                            highlighted: _dragging && _dragTarget == index,
                            glow: _dragging && _dragTarget == index,
                            onTap: () {
                              if (widget.selectedIndex == 1 && index == 1) {
                                widget.onCompose();
                              } else {
                                widget.onDestinationSelected(index);
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NavigationDragItem extends StatelessWidget {
  const _NavigationDragItem({
    required this.destination,
    required this.selected,
    required this.highlighted,
    required this.glow,
    required this.onTap,
  });

  final NavigationDestination destination;
  final bool selected;
  final bool highlighted;
  final bool glow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = selected || highlighted;
    final accent = scheme.primary;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 190),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: active ? accent.withValues(alpha: glow ? 0.19 : 0.11) : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: glow ? accent.withValues(alpha: 0.8) : Colors.transparent,
              width: 1,
            ),
            boxShadow: glow
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.42),
                      blurRadius: 17,
                      spreadRadius: 1,
                    ),
                  ]
                : const [],
          ),
          child: AnimatedScale(
            scale: glow ? 1.10 : 1,
            duration: const Duration(milliseconds: 190),
            curve: Curves.easeOutBack,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconTheme(
                  data: IconThemeData(
                    size: 23,
                    color: active ? accent : scheme.onSurfaceVariant,
                  ),
                  child: destination.icon,
                ),
                const SizedBox(height: 4),
                Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.1,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? accent : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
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


enum CalendarMode { year, month, week, day }

class ActivityCalendarPage extends StatefulWidget {
  const ActivityCalendarPage({super.key});

  @override
  State<ActivityCalendarPage> createState() => _ActivityCalendarPageState();
}

class _ActivityCalendarPageState extends State<ActivityCalendarPage> {
  DateTime selectedDate = DateTime.now();
  CalendarMode mode = CalendarMode.month;
  String selectedRegion = '全部中国境内';

  static const regions = [
    '全部中国境内',
    '中国大陆',
    '香港特别行政区',
    '澳门特别行政区',
    '台湾地区',
    '海外（暂未开放）',
  ];

  String get monthLabel => '${selectedDate.year}年${selectedDate.month}月';

  DateTime get weekStart {
    final date = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
    return date.subtract(Duration(days: date.weekday - 1));
  }

  void move(int amount) {
    setState(() {
      switch (mode) {
        case CalendarMode.year:
          selectedDate = DateTime(selectedDate.year + amount, selectedDate.month, 1);
        case CalendarMode.month:
          selectedDate = DateTime(selectedDate.year, selectedDate.month + amount, 1);
        case CalendarMode.week:
          selectedDate = selectedDate.add(Duration(days: amount * 7));
        case CalendarMode.day:
          selectedDate = selectedDate.add(Duration(days: amount));
      }
    });
  }

  void chooseDate(DateTime date) {
    setState(() {
      selectedDate = date;
      mode = CalendarMode.day;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = mode == CalendarMode.year
        ? '${selectedDate.year}年活动总览'
        : mode == CalendarMode.month
            ? monthLabel
            : mode == CalendarMode.week
                ? '本周 · ${_dateLabel(weekStart)} - ${_dateLabel(weekStart.add(const Duration(days: 6)))}'
                : '${selectedDate.year}年${selectedDate.month}月${selectedDate.day}日';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Icon(Icons.pets, size: 25),
            const SizedBox(width: 9),
            const Expanded(
              child: Text('兽聚活动日历', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            ),
            const Chip(
              avatar: Icon(Icons.location_on_outlined, size: 16),
              label: Text('中国境内活动'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text('按年、月、周、日发现兽聚与线下活动。中国境内活动范围包括中国大陆、香港特别行政区、澳门特别行政区和台湾地区。'),
        const SizedBox(height: 12),
        const Text('地区筛选', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 7,
          runSpacing: 4,
          children: [
            for (final region in regions)
              ChoiceChip(
                label: Text(region),
                selected: selectedRegion == region,
                onSelected: region == '海外（暂未开放）'
                    ? null
                    : (_) => setState(() => selectedRegion = region),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Row(
                  children: [
                    Icon(Icons.policy_outlined, size: 20),
                    SizedBox(width: 8),
                    Expanded(child: Text('地区分类与平台立场', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                ),
                SizedBox(height: 8),
                Text('绒音立场说明：香港、澳门、台湾是中国不可分割的一部分。活动日历将香港特别行政区、澳门特别行政区和台湾地区与中国大陆分开列出，仅用于活动举办地点的检索、展示和管理；这种分类不表示这些地区属于海外，也不表示它们与中国分离。上述地区均纳入绒音的中国境内活动范围。'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 7,
          children: [
            _modeChip('年', CalendarMode.year),
            _modeChip('月', CalendarMode.month),
            _modeChip('周', CalendarMode.week),
            _modeChip('日', CalendarMode.day),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: '上一个',
                      onPressed: () => move(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(title, textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    IconButton(
                      tooltip: '下一个',
                      onPressed: () => move(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                    TextButton(onPressed: () => setState(() => selectedDate = DateTime.now()),
                        child: const Text('今天')),
                  ],
                ),
                const SizedBox(height: 8),
                if (mode == CalendarMode.year) _buildYearView(),
                if (mode == CalendarMode.month) _buildMonthView(),
                if (mode == CalendarMode.week) _buildWeekView(),
                if (mode == CalendarMode.day) _buildDayView(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '当前是日历界面原型，活动数据服务尚未接入，因此不会编造或显示虚假的兽聚。后续正式活动需由已认证主办方提交并通过审核。',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _modeChip(String label, CalendarMode value) => ChoiceChip(
        label: Text(label),
        selected: mode == value,
        onSelected: (_) => setState(() => mode = value),
      );

  Widget _buildYearView() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 12,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3, childAspectRatio: 1.8, crossAxisSpacing: 8, mainAxisSpacing: 8,
      ),
      itemBuilder: (context, index) => OutlinedButton(
        onPressed: () => setState(() {
          selectedDate = DateTime(selectedDate.year, index + 1, 1);
          mode = CalendarMode.month;
        }),
        child: Text('${index + 1}月'),
      ),
    );
  }

  Widget _buildMonthView() {
    final first = DateTime(selectedDate.year, selectedDate.month, 1);
    final offset = first.weekday - 1;
    final days = DateTime(selectedDate.year, selectedDate.month + 1, 0).day;
    return Column(
      children: [
        _weekdayHeader(),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: ((offset + days + 6) ~/ 7) * 7,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7, childAspectRatio: 1, mainAxisSpacing: 4,
          ),
          itemBuilder: (context, index) {
            final day = index - offset + 1;
            if (day < 1 || day > days) return const SizedBox.shrink();
            final date = DateTime(selectedDate.year, selectedDate.month, day);
            final isSelected = date.year == selectedDate.year &&
                date.month == selectedDate.month && date.day == selectedDate.day;
            return InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => chooseDate(date),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? Theme.of(context).colorScheme.primaryContainer : null,
                  shape: BoxShape.circle,
                ),
                child: Text('$day', style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? Theme.of(context).colorScheme.onPrimaryContainer : null,
                )),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _weekdayHeader() => Row(
    children: [
      for (final day in ['一', '二', '三', '四', '五', '六', '日'])
        Expanded(child: Center(child: Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(day, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ))),
    ],
  );

  Widget _buildWeekView() {
    return Column(
      children: List.generate(7, (index) {
        final date = weekStart.add(Duration(days: index));
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(child: Text('${date.day}')),
          title: Text(['星期一','星期二','星期三','星期四','星期五','星期六','星期日'][index]),
          subtitle: Text(_dateLabel(date)),
          trailing: Text('暂无已核实活动', style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          onTap: () => chooseDate(date),
        );
      }),
    );
  }

  Widget _buildDayView() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Icon(Icons.event_busy_outlined, size: 38, color: Theme.of(context).colorScheme.onSurfaceVariant),
          SizedBox(height: 10),
          Text('暂无已核实的兽聚活动'),
          SizedBox(height: 5),
          Text('活动数据接入后，这里会显示举办地点、时间和主办方。',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }

  String _dateLabel(DateTime date) => '${date.month}月${date.day}日';
}
