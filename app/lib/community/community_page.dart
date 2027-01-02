import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'rongyin_expression_picker.dart';
import 'private_messages_preview_page.dart';
import 'community_submission_page.dart';
import '../visual/rongyin_modal.dart';
import '../visual/visual_settings_controller.dart';

class CommunityPage extends StatefulWidget {
  const CommunityPage({this.settings, super.key});

  final VisualSettingsController? settings;

  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage> {
  static const _storageKey = 'rongyin.community.local_posts.v1';
  static const _tabs = ['推荐', '关注', '最新'];
  final List<_CommunityPost> _posts = [];
  bool _loading = true;
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _posts
          ..clear()
          ..addAll(decoded.map((item) =>
              _CommunityPost.fromJson(Map<String, dynamic>.from(item as Map))));
      }
    } catch (_) {
      // Keep the community usable if a local draft is damaged.
    }
    if (mounted) setState(() => _loading = false);
  }

  static Future<void> _postWriteQueue = Future<void>.value();

  Future<void> _savePosts() async {
    final previous = _postWriteQueue;
    final completer = Completer<void>();
    _postWriteQueue = completer.future;
    await previous;
    try {
      final prefs = await SharedPreferences.getInstance();
      // Build the snapshot only after entering the queue so a later operation
      // cannot persist an older in-memory snapshot over a newer interaction.
      final snapshot = jsonEncode(_posts.map((post) => post.toJson()).toList());
      final saved = await prefs.setString(_storageKey, snapshot);
      if (!saved) throw StateError('系统未确认社区动态保存成功。');
    } finally {
      completer.complete();
    }
  }

  List<_CommunityPost> get _visiblePosts {
    if (_selectedTab == 1) return [];

    final posts = [..._posts];
    posts.sort((a, b) {
      if (_selectedTab == 0) {
        final byLikes = b.likes.compareTo(a.likes);
        if (byLikes != 0) return byLikes;
      }
      return b.createdAt.compareTo(a.createdAt);
    });
    return posts;
  }

  Future<void> _openComposePage({String? initialContent, String? draftId}) async {
    final submitted = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => CommunityComposePage(
        initialContent: initialContent,
        draftId: draftId,
      ),
    ));
    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已加入待联网提交队列；当前尚未上传服务器，也未公开展示。')),
      );
    }
  }

  Future<void> _openSubmissionCenter() async {
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => CommunitySubmissionCenterPage(
        onEditDraft: (item) async {
          if (!mounted) return;
          await _openComposePage(initialContent: item.content, draftId: item.id);
        },
      ),
    ));
  }

  Future<void> _toggleLike(_CommunityPost post) async {
    final previousLiked = post.liked;
    final previousLikes = post.likes;
    setState(() {
      post.liked = !previousLiked;
      post.likes = (previousLikes + (post.liked ? 1 : -1)).clamp(0, 999999).toInt();
    });
    try {
      await _savePosts();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        post.liked = previousLiked;
        post.likes = previousLikes;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('点赞状态保存失败，已恢复原状态：$error')),
      );
    }
  }

  Future<void> _openPostDetail(_CommunityPost post) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _CommunityPostDetailPage(
          post: post,
          settings: widget.settings,
          onSave: _savePosts,
          onDelete: () async {
            final index = _posts.indexWhere((item) => item.id == post.id);
            if (index < 0) return;
            setState(() => _posts.removeAt(index));
            try {
              await _savePosts();
            } catch (error) {
              if (!mounted) return;
              setState(() => _posts.insert(index.clamp(0, _posts.length).toInt(), post));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('动态删除失败，已恢复原内容：$error')),
              );
              rethrow;
            }
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<T?> _showCommunityDialog<T>({required WidgetBuilder builder}) {
    return showRongYinDialog<T>(
      context: context,
      builder: builder,
      maskEnabled: widget.settings?.maskEnabled ?? true,
      maskOpacity: widget.settings?.maskOpacity ?? 0.48,
    );
  }

  Future<void> _deletePost(_CommunityPost post) async {
    final confirmed = await _showCommunityDialog<bool>(
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这条动态？'),
        content: const Text('删除后，这条本地动态及其评论将从本机移除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final index = _posts.indexWhere((item) => item.id == post.id);
    if (index < 0) return;
    setState(() => _posts.removeAt(index));
    try {
      await _savePosts();
    } catch (error) {
      if (!mounted) return;
      setState(() => _posts.insert(index.clamp(0, _posts.length).toInt(), post));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('动态删除失败，已恢复原内容：$error')),
      );
    }
  }

  void _showLocalOnly(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature入口已预留，真实账号与社区服务接入后开放。')),
    );
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final posts = _visiblePosts;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('绒音社区', style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  )),
                  const SizedBox(height: 3),
                  Text('分享创作、兽设与生活中的小小灵感。',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: '草稿箱与投稿记录',
              onPressed: _openSubmissionCenter,
              icon: const Icon(Icons.inventory_2_outlined),
            ),
            IconButton(
              tooltip: '个人主页',
              onPressed: () => _showLocalOnly('个人主页与兽设展示'),
              icon: const Icon(Icons.account_circle_outlined),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => PrivateMessagesPreviewPage(settings: widget.settings),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      Icons.forum_rounded,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '私信与好友',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '查看会话、联系社区小伙伴',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded,
                    color: theme.colorScheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _openComposePage,
            icon: const Icon(Icons.edit_note_rounded),
            label: const Text('发布帖子'),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.48),
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: theme.colorScheme.onSecondaryContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '当前为本地预览阶段。草稿和投稿记录保存在本机；提交审核只会进入待联网提交队列，尚未上传服务器，不会公开展示。账号、好友、图片上传和云端动态服务尚未接入。',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<int>(
          segments: [
            for (var i = 0; i < _tabs.length; i++)
              ButtonSegment<int>(value: i, label: Text(_tabs[i])),
          ],
          selected: {_selectedTab},
          onSelectionChanged: (value) => setState(() => _selectedTab = value.first),
          showSelectedIcon: false,
        ),
        const SizedBox(height: 12),
        if (_loading)
          const Center(child: Padding(
            padding: EdgeInsets.all(28),
            child: CircularProgressIndicator(),
          ))
        else if (_selectedTab == 1)
          _CommunityEmptyState(
            icon: Icons.people_outline,
            title: '关注动态还未开放',
            description: '好友与关注关系接入后，这里会显示你关注的创作者动态。',
          )
        else if (posts.isEmpty)
          _CommunityEmptyState(
            icon: Icons.forum_outlined,
            title: '社区正在搭建中',
            description: '这里会展示社区动态。点击上方“发布帖子”即可进入独立发布页面；联网发布和其他用户内容将在服务端接入后开放。',
          )
        else
          ...posts.map((post) => _PostCard(
            post: post,
            onLike: () => _toggleLike(post),
            onOpen: () => _openPostDetail(post),
            onDelete: () => _deletePost(post),
          )),
      ],
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.post,
    required this.onLike,
    required this.onOpen,
    required this.onDelete,
  });

  final _CommunityPost post;
  final VoidCallback onLike;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = DateTime.fromMillisecondsSinceEpoch(post.createdAt);
    final timeLabel = '${date.month}月${date.day}日 ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(child: Icon(Icons.pets_rounded)),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('本机用户', style: TextStyle(fontWeight: FontWeight.w700)),
                      Text('本地动态', style: TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
                Text(timeLabel, style: theme.textTheme.labelSmall),
                PopupMenuButton<String>(
                  tooltip: '动态操作',
                  onSelected: (value) {
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'delete', child: Text('删除动态')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(post.content),
            const SizedBox(height: 10),
            const Divider(height: 1),
            Row(
              children: [
                TextButton.icon(
                  onPressed: onLike,
                  icon: Icon(post.liked ? Icons.favorite : Icons.favorite_border),
                  label: Text('喜欢 ${post.likes}'),
                ),
                const SizedBox(width: 10),
                TextButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.mode_comment_outlined),
                  label: Text('评论 ${post.comments.length}'),
                ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _CommunityPostDetailPage extends StatefulWidget {
  const _CommunityPostDetailPage({
    required this.post,
    required this.settings,
    required this.onSave,
    required this.onDelete,
  });

  final _CommunityPost post;
  final VisualSettingsController? settings;
  final Future<void> Function() onSave;
  final Future<void> Function() onDelete;

  @override
  State<_CommunityPostDetailPage> createState() => _CommunityPostDetailPageState();
}

class _CommunityPostDetailPageState extends State<_CommunityPostDetailPage> {
  final TextEditingController _commentController = TextEditingController();

  Future<T?> _showCommunityDialog<T>({required WidgetBuilder builder}) {
    return showRongYinDialog<T>(
      context: context,
      builder: builder,
      maskEnabled: widget.settings?.maskEnabled ?? true,
      maskOpacity: widget.settings?.maskOpacity ?? 0.48,
    );
  }

  Future<void> _publishComment() async {
    final value = _commentController.text.trim();
    if (value.isEmpty) return;
    final insertedIndex = widget.post.comments.length;
    setState(() => widget.post.comments.add(value));
    try {
      await widget.onSave();
      if (!mounted) return;
      _commentController.clear();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (insertedIndex < widget.post.comments.length &&
            widget.post.comments[insertedIndex] == value) {
          widget.post.comments.removeAt(insertedIndex);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('评论保存失败，请重试：$error')),
      );
    }
  }

  Future<void> _deleteComment(int index) async {
    final confirmed = await _showCommunityDialog<bool>(
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这条评论？'),
        content: const Text('这条评论将从本机动态中移除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final removed = widget.post.comments[index];
    setState(() => widget.post.comments.removeAt(index));
    try {
      await widget.onSave();
    } catch (error) {
      if (!mounted) return;
      setState(() => widget.post.comments.insert(
        index.clamp(0, widget.post.comments.length).toInt(),
        removed,
      ));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('评论删除失败，已恢复原内容：$error')),
      );
    }
  }

  Future<void> _deletePost() async {
    final confirmed = await _showCommunityDialog<bool>(
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这条动态？'),
        content: const Text('删除后，这条本地动态及其评论将从本机移除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.onDelete();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final date = DateTime.fromMillisecondsSinceEpoch(post.createdAt);
    return Scaffold(
      appBar: AppBar(
        title: const Text('动态详情'),
        actions: [
          IconButton(
            tooltip: '删除动态',
            onPressed: _deletePost,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(children: const [
                  CircleAvatar(child: Icon(Icons.pets_rounded)),
                  SizedBox(width: 10),
                  Text('本机用户', style: TextStyle(fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 8),
                Text('${date.month}月${date.day}日 ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}',
                    style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 16),
                SelectableText(post.content, style: Theme.of(context).textTheme.bodyLarge),
                const Divider(height: 28),
                Text('评论 ${post.comments.length}', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (post.comments.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('还没有评论，来留下第一条友善的留言吧。'),
                  )
                else
                  ...List.generate(post.comments.length, (index) {
                    final comment = post.comments[index];
                    return ListTile(
                      key: ValueKey('community-comment-${post.id}-$index'),
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(child: Icon(Icons.pets)),
                      title: Text(comment),
                      trailing: IconButton(
                        tooltip: '删除评论 ${index + 1}',
                        onPressed: () => _deleteComment(index),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    );
                  }),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 8, 12, MediaQuery.of(context).viewInsets.bottom > 0 ? 8 : 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      maxLength: 240,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _publishComment(),
                      decoration: const InputDecoration(
                        hintText: '写下友善的评论……',
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  RongYinExpressionButton(
                    settings: widget.settings,
                    onSelected: (value) {
                      _commentController.text = '${_commentController.text}$value';
                      _commentController.selection = TextSelection.collapsed(offset: _commentController.text.length);
                    },
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: '发布评论',
                    onPressed: _publishComment,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommunityEmptyState extends StatelessWidget {
  const _CommunityEmptyState({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 18),
      child: Column(
        children: [
          Icon(icon, size: 42, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(description, textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _CommunityPost {
  _CommunityPost({
    required this.id,
    required this.content,
    required this.createdAt,
    this.likes = 0,
    this.liked = false,
    List<String>? comments,
  }) : comments = comments ?? [];

  final String id;
  final String content;
  final int createdAt;
  int likes;
  bool liked;
  final List<String> comments;

  Map<String, dynamic> toJson() => {
    'id': id,
    'content': content,
    'createdAt': createdAt,
    'likes': likes,
    'liked': liked,
    'comments': comments,
  };

  factory _CommunityPost.fromJson(Map<String, dynamic> json) => _CommunityPost(
    id: json['id'] as String,
    content: json['content'] as String,
    createdAt: (json['createdAt'] as num).toInt(),
    likes: (json['likes'] as num?)?.toInt() ?? 0,
    liked: json['liked'] as bool? ?? false,
    comments: (json['comments'] as List<dynamic>?)?.cast<String>(),
  );
}
