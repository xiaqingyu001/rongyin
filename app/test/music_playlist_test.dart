import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/music_home_page.dart';
import 'package:rongyin_app/profile/my_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> openMyPage(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: MyPage())));
    await tester.pumpAndSettle();
  }

  Future<void> openMusicPage(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: MusicHomePage())));
    await tester.pumpAndSettle();
  }

  Future<void> scrollUntilVisible(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      300,
      scrollable: find.descendant(
        of: find.byKey(const PageStorageKey<String>('music-section-recommend')),
        matching: find.byType(Scrollable),
      ).first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> openCreateDialog(WidgetTester tester) async {
    await tester.tap(find.text('新建'));
    await tester.pumpAndSettle();
    expect(find.text('新建歌单'), findsOneWidget);
  }

  testWidgets('cancelling playlist creation closes the dialog without an error',
      (tester) async {
    await openMyPage(tester);
    await openCreateDialog(tester);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(find.text('新建歌单'), findsNothing);
    expect(find.text('还没有创建歌单'), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('rongyin.music.playlists.v1'), isNull);
  });

  testWidgets('creating a playlist trims and persists its name',
      (tester) async {
    await openMyPage(tester);
    await openCreateDialog(tester);

    await tester.enterText(find.byType(TextField).last, '  夜航歌单  ');
    await tester.tap(find.text('创建'));
    await tester.pumpAndSettle();

    expect(find.text('夜航歌单'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(
        prefs.getString('rongyin.music.playlists.v1')!) as List<dynamic>;
    expect(saved, hasLength(1));
    expect(saved.single['name'], '夜航歌单');
    expect(saved.single['trackIds'], isEmpty);
  });

  testWidgets('created playlist is restored after recreating My page',
      (tester) async {
    await openMyPage(tester);
    await openCreateDialog(tester);
    await tester.enterText(find.byType(TextField).last, '重启恢复测试');
    await tester.tap(find.text('创建'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: MyPage())));
    await tester.pumpAndSettle();

    expect(find.text('重启恢复测试'), findsOneWidget);
  });

  testWidgets('cancelling playlist deletion keeps the playlist', (tester) async {
    SharedPreferences.setMockInitialValues({
      'rongyin.music.playlists.v1': jsonEncode([
        {'id': 'keep-me', 'name': '保留歌单', 'trackIds': <String>[]},
      ]),
    });
    await openMyPage(tester);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除歌单'));
    await tester.pumpAndSettle();
    expect(find.text('删除歌单？'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(find.text('保留歌单'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(
        prefs.getString('rongyin.music.playlists.v1')!) as List<dynamic>;
    expect(saved, hasLength(1));
    expect(saved.single['id'], 'keep-me');
  });

  testWidgets('adding a track to a playlist persists by playlist ID',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'rongyin.music.tracks.v1': jsonEncode([
        {
          'id': 'track-1',
          'name': '示例歌曲',
          'location': '/music/example.mp3',
          'size': 1024,
          'importedAt': 1,
        },
      ]),
      'rongyin.music.playlists.v1': jsonEncode([
        {'id': 'playlist-1', 'name': '收藏歌单', 'trackIds': <String>[]},
      ]),
    });
    await openMusicPage(tester);

    await scrollUntilVisible(tester, find.text('示例歌曲'));
    final trackTile = find.ancestor(
      of: find.text('示例歌曲'),
      matching: find.byType(ListTile),
    );
    await tester.tap(find.descendant(
      of: trackTile,
      matching: find.byType(PopupMenuButton<String>),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加到歌单'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(SimpleDialog),
      matching: find.text('收藏歌单'),
    ));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(
        prefs.getString('rongyin.music.playlists.v1')!) as List<dynamic>;
    expect(saved, hasLength(1));
    expect(saved.single['id'], 'playlist-1');
    expect(saved.single['trackIds'], ['track-1']);
    expect(find.text('已添加到歌单。'), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
  });

  testWidgets('empty playlist name is rejected', (tester) async {
    await openMyPage(tester);
    await openCreateDialog(tester);

    await tester.tap(find.text('创建'));
    await tester.pumpAndSettle();

    expect(find.text('歌单名称不能为空。'), findsOneWidget);
  });

  testWidgets('duplicate playlist names are rejected', (tester) async {
    SharedPreferences.setMockInitialValues({
      'rongyin.music.playlists.v1': jsonEncode([
        {'id': 'existing', 'name': '夜航', 'trackIds': <String>[]},
      ]),
    });
    await openMyPage(tester);
    await openCreateDialog(tester);

    await tester.enterText(find.byType(TextField).last, '夜航');
    await tester.tap(find.text('创建'));
    await tester.pumpAndSettle();

    expect(find.text('已经存在同名歌单，请换一个名称。'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(
        prefs.getString('rongyin.music.playlists.v1')!) as List<dynamic>;
    expect(saved, hasLength(1));
  });

  testWidgets('tapping a playlist opens its track list', (tester) async {
    SharedPreferences.setMockInitialValues({
      'rongyin.music.tracks.v1': jsonEncode([
        {
          'id': 'track-in-playlist',
          'name': '歌单里的歌曲',
          'location': '/music/playlist-track.mp3',
          'size': 2048,
          'importedAt': 1,
        },
      ]),
      'rongyin.music.playlists.v1': jsonEncode([
        {
          'id': 'playlist-open',
          'name': '可打开的歌单',
          'trackIds': ['track-in-playlist'],
        },
      ]),
    });
    await openMyPage(tester);

    await tester.tap(find.text('可打开的歌单'));
    await tester.pumpAndSettle();

    expect(find.text('可打开的歌单'), findsOneWidget);
    expect(find.text('歌单里的歌曲'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
  });

  testWidgets('an empty playlist opens with an empty-state message',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'rongyin.music.playlists.v1': jsonEncode([
        {'id': 'empty-playlist', 'name': '空歌单', 'trackIds': <String>[]},
      ]),
    });
    await openMyPage(tester);

    await tester.tap(find.text('空歌单'));
    await tester.pumpAndSettle();

    expect(find.text('空歌单'), findsOneWidget);
    expect(find.text('这个歌单还没有歌曲。'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('malformed playlist entries are skipped without breaking valid playlists',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'rongyin.music.playlists.v1': jsonEncode([
        {
          'id': 'valid-playlist',
          'name': '正常歌单',
          'trackIds': ['track-1', '', 42, 'track-1'],
        },
        {'id': 'missing-name', 'trackIds': <String>[]},
        {'name': '缺少编号', 'trackIds': <String>[]},
        {'id': 'bad-tracks', 'name': '异常歌曲列表', 'trackIds': 'not-a-list'},
        'not-a-playlist-object',
      ]),
    });
    await openMyPage(tester);

    expect(find.text('正常歌单'), findsOneWidget);
    expect(find.text('缺少编号'), findsNothing);
    expect(find.text('异常歌曲列表'), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
  });

  testWidgets('corrupted playlist JSON does not block other music library data',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'rongyin.music.tracks.v1': jsonEncode([
        {
          'id': 'track-still-loads',
          'name': '仍可读取的歌曲',
          'location': '/music/still-loads.mp3',
          'size': 512,
          'importedAt': 1,
        },
      ]),
      'rongyin.music.playlists.v1': '{broken-json',
    });
    await openMusicPage(tester);

    await scrollUntilVisible(tester, find.text('仍可读取的歌曲'));
    expect(find.text('仍可读取的歌曲'), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
  });

  testWidgets('malformed track entries are skipped without blocking valid music data',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'rongyin.music.tracks.v1': jsonEncode([
        {
          'id': 'valid-track',
          'name': '正常歌曲仍可读取',
          'location': '/music/valid.mp3',
          'size': 1024,
          'importedAt': 1,
        },
        {'id': 'broken-track', 'name': '缺少文件位置'},
        'not-a-track-object',
      ]),
      'rongyin.music.playlists.v1': jsonEncode([
        {'id': 'playlist-kept', 'name': '歌单仍可读取', 'trackIds': <String>[]},
      ]),
    });
    await openMusicPage(tester);

    await scrollUntilVisible(tester, find.text('正常歌曲仍可读取'));
    expect(find.text('正常歌曲仍可读取'), findsOneWidget);
    expect(find.text('缺少文件位置'), findsNothing);
    expect(find.text('歌单仍可读取'), findsOneWidget);
    expect(find.text('部分异常歌曲记录已跳过；其他可读取的数据已正常保留。'),
        findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
  });

  testWidgets('corrupted track JSON does not block playlists from loading',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'rongyin.music.tracks.v1': '{broken-json',
      'rongyin.music.playlists.v1': jsonEncode([
        {'id': 'playlist-after-error', 'name': '损坏曲库后仍显示歌单', 'trackIds': <String>[]},
      ]),
    });
    await openMusicPage(tester);

    expect(find.text('损坏曲库后仍显示歌单'), findsOneWidget);
    expect(find.text('音乐数据损坏；其他可读取的数据已正常保留。'), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
  });
  testWidgets('invalid favorites and history values do not block tracks and playlists',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'rongyin.music.tracks.v1': jsonEncode([
        {
          'id': 'track-safe',
          'name': '仍可读取的歌曲',
          'location': '/music/safe.mp3',
          'size': 512,
          'importedAt': 1,
        },
      ]),
      'rongyin.music.favorites.v1': 42,
      'rongyin.music.playlists.v1': jsonEncode([
        {'id': 'playlist-safe', 'name': '仍可读取的歌单', 'trackIds': ['track-safe']},
      ]),
      'rongyin.music.history.v1': {'invalid': true},
    });
    await openMusicPage(tester);

    await scrollUntilVisible(tester, find.text('仍可读取的歌曲'));
    expect(find.text('仍可读取的歌曲'), findsOneWidget);
    expect(find.textContaining('收藏数据无法读取'), findsOneWidget);
    expect(find.textContaining('播放记录无法读取'), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get('rongyin.music.favorites.v1'), 42);
    expect(prefs.get('rongyin.music.history.v1'), {'invalid': true});
    final savedPlaylists = jsonDecode(
        prefs.getString('rongyin.music.playlists.v1')!) as List<dynamic>;
    expect(savedPlaylists.single['id'], 'playlist-safe');
  });

}
