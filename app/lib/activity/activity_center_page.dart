import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'activity_event.dart';
import 'activity_repository.dart';

class ActivityCenterPage extends StatefulWidget {
  const ActivityCenterPage({super.key, this.repository});

  final ActivityRepository? repository;

  @override
  State<ActivityCenterPage> createState() => _ActivityCenterPageState();
}

class _ActivityCenterPageState extends State<ActivityCenterPage> {
  late final ActivityRepository _repository = widget.repository ?? ActivityRepository();
  final TextEditingController _searchController = TextEditingController();
  int _tab = 0;
  String _category = '全部';
  String _region = '全部中国境内';
  List<ActivityEvent> _drafts = const [];
  bool _loading = true;
  String? _loadError;

  static const _categories = ['全部', '兽聚', '音乐演出', '音乐节', '创作者交流', '展会', '线下聚会'];
  static const _regions = ['全部中国境内', '中国大陆', '香港特别行政区', '澳门特别行政区', '台湾地区'];

  @override
  void initState() {
    super.initState();
    _loadDrafts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDrafts() async {
    try {
      final drafts = await _repository.loadDrafts();
      if (!mounted) return;
      setState(() {
        _drafts = drafts;
        _loading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = '读取本地草稿失败：$error';
      });
    }
  }

  Future<void> _createDraft([ActivityEvent? existing]) async {
    final result = await showDialog<ActivityEvent>(
      context: context,
      builder: (context) => _CreateActivityDraftDialog(existing: existing),
    );
    if (result == null) return;
    try {
      await _repository.saveDraft(result);
      await _loadDrafts();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('活动草稿已保存在本机，尚未发布或提交审核。')),
      );
      setState(() => _tab = 2);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('保存失败：$error')),
      );
    }
  }

  Future<void> _openDraftDetails(ActivityEvent event) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => _ActivityDraftDetailPage(
          event: event,
          onEdit: () {
            Navigator.of(context).pop();
            _createDraft(event);
          },
        ),
      ),
    );
  }

  Future<void> _deleteDraft(ActivityEvent event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除活动草稿？'),
        content: Text('将删除「${event.title}」的本机草稿。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('删除')),
        ],
      ),
    );
    if (confirmed != true) return;
    await _repository.deleteDraft(event.id);
    await _loadDrafts();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final filteredDrafts = _drafts.where((event) {
      final matchesQuery = query.isEmpty ||
          event.title.toLowerCase().contains(query) ||
          event.city.toLowerCase().contains(query) ||
          event.organizerName.toLowerCase().contains(query);
      final matchesCategory = _category == '全部' || event.category == _category;
      final matchesRegion = _region == '全部中国境内' || event.region == _region;
      return matchesQuery && matchesCategory && matchesRegion;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('活动中心', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
            ),
            FilledButton.tonalIcon(
              onPressed: _createDraft,
              icon: const Icon(Icons.add),
              label: const Text('创建活动'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '发现兽聚、音乐演出、创作者交流与线下活动。',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('发现'), icon: Icon(Icons.explore_outlined)),
            ButtonSegment(value: 1, label: Text('日历'), icon: Icon(Icons.calendar_month_outlined)),
            ButtonSegment(value: 2, label: Text('我的活动'), icon: Icon(Icons.event_note_outlined)),
          ],
          selected: {_tab},
          onSelectionChanged: (value) => setState(() => _tab = value.first),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _searchController,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: '搜索活动、城市或主办方',
            suffixIcon: IconButton(
              tooltip: '清除搜索',
              onPressed: () {
                _searchController.clear();
                setState(() {});
              },
              icon: const Icon(Icons.close),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        const Text('活动类型', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        _chipRow(_categories, _category, (value) => setState(() => _category = value)),
        const SizedBox(height: 10),
        const Text('活动地区', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        _chipRow(_regions, _region, (value) => setState(() => _region = value)),
        const SizedBox(height: 14),
        if (_loadError != null)
          Card(
            child: ListTile(
              leading: const Icon(Icons.warning_amber_outlined),
              title: const Text('本地草稿读取异常'),
              subtitle: Text(_loadError!),
              trailing: IconButton(onPressed: _loadDrafts, icon: const Icon(Icons.refresh)),
            ),
          ),
        if (_tab == 0) _buildDiscovery(),
        if (_tab == 1) _buildCalendar(filteredDrafts),
        if (_tab == 2) _buildMyActivities(filteredDrafts),
      ],
    );
  }

  Widget _chipRow(List<String> values, String selected, ValueChanged<String> onSelected) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final value in values)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: ChoiceChip(
                label: Text(value),
                selected: selected == value,
                onSelected: (_) => onSelected(value),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDiscovery() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _ActivitySectionTitle(title: '正在发生', subtitle: '实时活动将在服务接入并通过审核后展示'),
        const SizedBox(height: 8),
        const _EmptyActivityState(
          icon: Icons.explore_outlined,
          title: '活动发现正在准备中',
          message: '目前还没有接入经过核实的线上活动数据。我们不会用虚构活动填充列表。',
        ),
        const SizedBox(height: 16),
        const _ActivitySectionTitle(title: '活动类型', subtitle: '从兽聚到音乐现场，活动中心不止日历'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in const [
              ('兽聚', Icons.pets_outlined),
              ('音乐演出', Icons.mic_none_rounded),
              ('音乐节', Icons.festival_outlined),
              ('创作者交流', Icons.groups_2_outlined),
              ('展会', Icons.storefront_outlined),
            ])
              ActionChip(
                avatar: Icon(item.$2, size: 18),
                label: Text(item.$1),
                onPressed: () => setState(() {
                  _category = item.$1;
                  _tab = 1;
                }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildCalendar(List<ActivityEvent> drafts) {
    final sorted = [...drafts]..sort((a, b) => a.startAt.compareTo(b.startAt));
    final now = DateTime.now();
    final upcoming = sorted.where((event) => !event.endAt.isBefore(now)).toList();
    final past = sorted.where((event) => event.endAt.isBefore(now)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _ActivitySectionTitle(
          title: '活动日历',
          subtitle: '按活动时间整理本机草稿；公开活动将在服务接入后展示',
        ),
        const SizedBox(height: 8),
        const _EmptyActivityState(
          icon: Icons.calendar_today_outlined,
          title: '暂无已核实的公开活动',
          message: '公开活动数据将在活动服务接入后显示。你的本机草稿不会被误认为已发布活动。',
        ),
        if (upcoming.isNotEmpty) ...[
          const SizedBox(height: 16),
          const _ActivitySectionTitle(title: '即将开始', subtitle: '按开始时间从近到远排列'),
          const SizedBox(height: 8),
          for (final event in upcoming)
            _ActivityDraftCard(
              event: event,
              onOpen: () => _openDraftDetails(event),
              onEdit: () => _createDraft(event),
              onDelete: () => _deleteDraft(event),
            ),
        ],
        if (past.isNotEmpty) ...[
          const SizedBox(height: 16),
          const _ActivitySectionTitle(title: '已过活动时间', subtitle: '这些草稿仍保留在本机，可继续编辑'),
          const SizedBox(height: 8),
          for (final event in past.reversed)
            _ActivityDraftCard(
              event: event,
              onOpen: () => _openDraftDetails(event),
              onEdit: () => _createDraft(event),
              onDelete: () => _deleteDraft(event),
            ),
        ],
        if (drafts.isEmpty) ...[
          const SizedBox(height: 12),
          const _EmptyActivityState(
            icon: Icons.event_note_outlined,
            title: '暂无本机活动草稿',
            message: '创建活动草稿后，会按活动时间显示在这里。',
          ),
        ],
      ],
    );
  }

  Future<void> _exportActivityDrafts() async {
    try {
      final backup = await _repository.exportDraftsJson();
      await Clipboard.setData(ClipboardData(text: backup));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('活动草稿备份 JSON 已复制。请粘贴到安全位置保存。')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导出备份失败：$error')),
      );
    }
  }

  Future<void> _importActivityDrafts() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      final bytes = result.files.single.bytes;
      if (bytes == null || bytes.isEmpty) {
        throw const FormatException('无法读取备份文件内容。');
      }
      final imported = await _repository.importDraftsJson(utf8.decode(bytes));
      await _loadDrafts();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(imported == 0 ? '备份中没有可导入的有效草稿。' : '已导入 $imported 条活动草稿。')),
      );
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('备份文件无法识别：${error.message}')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导入备份失败：$error')),
      );
    }
  }

  Widget _buildMyActivities(List<ActivityEvent> drafts) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: CircularProgressIndicator(),
        ),
      );
    }
    final sorted = [...drafts]..sort((a, b) => a.startAt.compareTo(b.startAt));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _ActivitySectionTitle(
          title: '我的活动',
          subtitle: '管理你在本机创建的活动草稿，按活动开始时间排列',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _exportActivityDrafts,
              icon: const Icon(Icons.content_copy_outlined),
              label: const Text('复制备份 JSON'),
            ),
            OutlinedButton.icon(
              onPressed: _importActivityDrafts,
              icon: const Icon(Icons.file_open_outlined),
              label: const Text('导入备份文件'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (sorted.isEmpty)
          const _EmptyActivityState(
            icon: Icons.event_note_outlined,
            title: '还没有活动草稿',
            message: '可以先创建活动草稿，完善时间、地点和介绍。服务器接入前，草稿只保存在当前设备。',
          )
        else
          for (final event in sorted)
            _ActivityDraftCard(
              event: event,
              onOpen: () => _openDraftDetails(event),
              onEdit: () => _createDraft(event),
              onDelete: () => _deleteDraft(event),
            ),
      ],
    );
  }
}

class _CreateActivityDraftDialog extends StatefulWidget {
  const _CreateActivityDraftDialog({this.existing});

  final ActivityEvent? existing;

  @override
  State<_CreateActivityDraftDialog> createState() => _CreateActivityDraftDialogState();
}

class _CreateActivityDraftDialogState extends State<_CreateActivityDraftDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _city = TextEditingController();
  final _venue = TextEditingController();
  final _organizer = TextEditingController();
  final _description = TextEditingController();
  final _registrationRules = TextEditingController();
  final _capacity = TextEditingController();
  final _requirements = TextEditingController();
  final _contactInfo = TextEditingController();
  late String _category;
  late String _region;
  late DateTime _start;
  late DateTime _end;
  DateTime? _registrationDeadline;
  String? _coverImageBase64;

  @override
  void initState() {
    super.initState();
    final event = widget.existing;
    _title.text = event?.title ?? '';
    _city.text = event?.city ?? '';
    _venue.text = event?.venue ?? '';
    _organizer.text = event?.organizerName ?? '';
    _description.text = event?.description ?? '';
    _registrationRules.text = event?.registrationRules ?? '';
    _capacity.text = event?.capacity?.toString() ?? '';
    _requirements.text = event?.requirements ?? '';
    _contactInfo.text = event?.contactInfo ?? '';
    _registrationDeadline = event?.registrationDeadline;
    _coverImageBase64 = event?.coverImageBase64;
    _category = event?.category ?? '兽聚';
    _region = event?.region ?? '中国大陆';
    _start = event?.startAt ?? DateTime.now().add(const Duration(days: 14));
    _end = event?.endAt ?? DateTime.now().add(const Duration(days: 14, hours: 6));
  }

  @override
  void dispose() {
    _title.dispose();
    _city.dispose();
    _venue.dispose();
    _organizer.dispose();
    _description.dispose();
    _registrationRules.dispose();
    _capacity.dispose();
    _requirements.dispose();
    _contactInfo.dispose();
    super.dispose();
  }

  Future<void> _chooseCoverImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('无法读取图片内容，请重新选择图片。')),
        );
        return;
      }
      if (bytes.length > 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('当前版本封面图片不能超过 1 MB，请先压缩图片。')),
        );
        return;
      }
      setState(() => _coverImageBase64 = base64Encode(bytes));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('选择封面失败：$error')),
      );
    }
  }

  String? get _scheduleError {
    if (!_end.isAfter(_start)) return '结束时间必须晚于开始时间。';
    if (_registrationDeadline != null && _registrationDeadline!.isAfter(_start)) {
      return '报名截止时间必须早于或等于活动开始时间。';
    }
    return null;
  }

  Future<void> _chooseDate(bool isStart) async {
    final initial = isStart ? _start : _end;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (date == null || !mounted) return;
    setState(() {
      final value = DateTime(date.year, date.month, date.day, initial.hour, initial.minute);
      if (isStart) {
        _start = value;
      } else {
        _end = value;
      }
    });
  }

  Future<void> _chooseTime(bool isStart) async {
    final initial = isStart ? _start : _end;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    setState(() {
      final value = DateTime(
        initial.year, initial.month, initial.day, time.hour, time.minute,
      );
      if (isStart) {
        _start = value;
      } else {
        _end = value;
      }
    });
  }

  Future<void> _chooseRegistrationDeadline() async {
    final initial = _registrationDeadline ?? _start;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (date == null || !mounted) return;
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: _registrationDeadline == null
          ? const TimeOfDay(hour: 18, minute: 0)
          : TimeOfDay.fromDateTime(_registrationDeadline!),
    );
    if (selectedTime == null || !mounted) return;
    setState(() {
      _registrationDeadline = DateTime(
        date.year, date.month, date.day, selectedTime.hour, selectedTime.minute,
      );
    });
  }

  Future<void> _previewAndSave() async {
    if (!_formKey.currentState!.validate()) return;
    final scheduleError = _scheduleError;
    if (scheduleError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(scheduleError)),
      );
      return;
    }

    final event = ActivityEvent(
      id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: _title.text.trim(),
      category: _category,
      region: _region,
      city: _city.text.trim(),
      venue: _venue.text.trim(),
      startAt: _start,
      endAt: _end,
      organizerName: _organizer.text.trim(),
      description: _description.text.trim(),
      registrationRules: _registrationRules.text.trim(),
      capacity: _capacity.text.trim().isEmpty ? null : int.parse(_capacity.text.trim()),
      registrationDeadline: _registrationDeadline,
      requirements: _requirements.text.trim(),
      contactInfo: _contactInfo.text.trim(),
      coverImageBase64: _coverImageBase64,
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (previewContext) => AlertDialog(
        title: const Text('活动草稿预览'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (event.coverImageBase64 != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.memory(
                        _decodeCoverImage(event.coverImageBase64!) ?? Uint8List(0),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          alignment: Alignment.center,
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  event.title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    Chip(label: Text(event.category)),
                    Chip(label: Text(event.region)),
                    const Chip(
                      avatar: Icon(Icons.edit_note, size: 16),
                      label: Text('本机草稿'),
                    ),
                  ],
                ),
                const Divider(height: 22),
                _ActivityPreviewRow(
                  icon: Icons.schedule_outlined,
                  label: '活动时间',
                  value: '${_dateTimeText(event.startAt)}\n至 ${_dateTimeText(event.endAt)}',
                ),
                _ActivityPreviewRow(
                  icon: Icons.location_on_outlined,
                  label: '活动地点',
                  value: [event.city, event.venue]
                      .where((value) => value.trim().isNotEmpty).join(' · '),
                ),
                _ActivityPreviewRow(
                  icon: Icons.groups_outlined,
                  label: '主办方',
                  value: event.organizerName,
                ),
                _ActivityPreviewRow(
                  icon: Icons.event_busy_outlined,
                  label: '报名截止',
                  value: event.registrationDeadline == null
                      ? '暂未设置' : _dateTimeText(event.registrationDeadline!),
                ),
                _ActivityPreviewRow(
                  icon: Icons.people_outline,
                  label: '人数上限',
                  value: event.capacity?.toString() ?? '暂未设置',
                ),
                _ActivityPreviewRow(
                  icon: Icons.rule_outlined,
                  label: '报名规则',
                  value: event.registrationRules,
                ),
                _ActivityPreviewRow(
                  icon: Icons.fact_check_outlined,
                  label: '参与要求',
                  value: event.requirements,
                ),
                _ActivityPreviewRow(
                  icon: Icons.contact_support_outlined,
                  label: '联系方式',
                  value: event.contactInfo,
                ),
                const Divider(height: 22),
                const Text('活动介绍', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(event.description.trim().isEmpty
                    ? '暂未填写活动介绍。' : event.description),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    '保存前检查：当前资料将只保存在本机。确认后仍然不会提交审核或公开发布，主办方身份未经平台核验，也不能接受报名。',
                    style: TextStyle(fontSize: 12, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(previewContext, false),
            child: const Text('返回修改'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(previewContext, true),
            child: const Text('确认保存草稿'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      Navigator.pop(context, event);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? '创建活动草稿' : '编辑活动草稿'),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ActivityCoverPicker(
                  imageBase64: _coverImageBase64,
                  onChoose: _chooseCoverImage,
                  onRemove: _coverImageBase64 == null ? null : () => setState(() => _coverImageBase64 = null),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: '活动名称 *'),
                  validator: (value) => value == null || value.trim().isEmpty ? '请填写活动名称' : null,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: '活动类型'),
                  items: const ['兽聚', '音乐演出', '音乐节', '创作者交流', '展会', '线下聚会']
                      .map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
                  onChanged: (value) => setState(() => _category = value ?? _category),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _region,
                  decoration: const InputDecoration(labelText: '活动地区'),
                  items: const ['中国大陆', '香港特别行政区', '澳门特别行政区', '台湾地区']
                      .map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
                  onChanged: (value) => setState(() => _region = value ?? _region),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _city,
                  decoration: const InputDecoration(labelText: '城市 *'),
                  validator: (value) => value == null || value.trim().isEmpty ? '请填写城市' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(controller: _venue, decoration: const InputDecoration(labelText: '详细地点')),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _organizer,
                  decoration: const InputDecoration(labelText: '主办方名称 *'),
                  validator: (value) => value == null || value.trim().isEmpty ? '请填写主办方名称' : null,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: OutlinedButton.icon(
                      onPressed: () => _chooseDate(true),
                      icon: const Icon(Icons.event),
                      label: Text('开始日期：${_dateText(_start)}'),
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: OutlinedButton.icon(
                      onPressed: () => _chooseDate(false),
                      icon: const Icon(Icons.event_available),
                      label: Text('结束日期：${_dateText(_end)}'),
                    )),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: OutlinedButton.icon(
                      onPressed: () => _chooseTime(true),
                      icon: const Icon(Icons.schedule),
                      label: Text('开始时间：${_timeText(_start)}'),
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: OutlinedButton.icon(
                      onPressed: () => _chooseTime(false),
                      icon: const Icon(Icons.schedule_outlined),
                      label: Text('结束时间：${_timeText(_end)}'),
                    )),
                  ],
                ),
                if (_scheduleError != null) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _scheduleError!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                TextFormField(
                  controller: _description,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: '活动介绍'),
                ),
                const SizedBox(height: 16),
                const Align(alignment: Alignment.centerLeft, child: Text('报名信息（草稿字段）', style: TextStyle(fontWeight: FontWeight.w700))),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _registrationRules,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: '报名规则', hintText: '例如：是否需要审核、报名后注意事项'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _capacity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: '人数上限（选填）', hintText: '留空表示暂未设置'),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return null;
                    final number = int.tryParse(text);
                    return number == null || number <= 0 ? '请输入大于 0 的整数' : null;
                  },
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(
                    onPressed: _chooseRegistrationDeadline,
                    icon: const Icon(Icons.event_busy_outlined),
                    label: Text(_registrationDeadline == null ? '设置报名截止时间' : '截止：${_dateTimeText(_registrationDeadline!)}'),
                  )),
                  if (_registrationDeadline != null)
                    IconButton(tooltip: '清除截止日期', onPressed: () => setState(() => _registrationDeadline = null), icon: const Icon(Icons.clear)),
                ]),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _requirements,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: '参与要求', hintText: '例如：年龄要求、携带物品、入场须知'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _contactInfo,
                  decoration: const InputDecoration(labelText: '联系方式（选填）', hintText: '建议填写公开的活动联系渠道，避免个人敏感信息'),
                ),
                const SizedBox(height: 8),
                const Text(
                  '当前仅保存本机草稿，不代表主办方已认证，也不会公开发布或接受报名。',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton.icon(
          onPressed: _previewAndSave,
          icon: const Icon(Icons.preview_outlined),
          label: const Text('预览并继续'),
        ),
      ],
    );
  }
}

Uint8List? _decodeCoverImage(String encoded) {
  try {
    final bytes = base64Decode(encoded);
    return bytes.isEmpty ? null : bytes;
  } catch (_) {
    return null;
  }
}

class _ActivityPreviewRow extends StatelessWidget {
  const _ActivityPreviewRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 9),
        SizedBox(
          width: 70,
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        Expanded(child: Text(value.trim().isEmpty ? '暂未填写' : value)),
      ],
    ),
  );
}

class _ActivityCoverPicker extends StatelessWidget {
  const _ActivityCoverPicker({
    required this.imageBase64,
    required this.onChoose,
    required this.onRemove,
  });

  final String? imageBase64;
  final VoidCallback onChoose;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Text('活动封面', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: imageBase64 == null
                ? Container(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [Icon(Icons.add_photo_alternate_outlined, size: 34), SizedBox(height: 6), Text('尚未选择封面')],
                    ),
                  )
                : Image.memory(
                    _decodeCoverImage(imageBase64!) ?? Uint8List(0),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      alignment: Alignment.center,
                      child: const Icon(Icons.broken_image_outlined, size: 30),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            OutlinedButton.icon(onPressed: onChoose, icon: const Icon(Icons.photo_library_outlined), label: Text(imageBase64 == null ? '选择图片' : '更换封面')),
            if (onRemove != null) ...[
              const SizedBox(width: 8),
              TextButton.icon(onPressed: onRemove, icon: const Icon(Icons.delete_outline), label: const Text('移除')),
            ],
          ],
        ),
        const Text('支持设备图片选择；当前版本单张封面限制为 1 MB，图片仅保存在本机草稿中。', style: TextStyle(fontSize: 11)),
      ],
    );
  }
}

class _ActivitySectionTitle extends StatelessWidget {
  const _ActivitySectionTitle({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      const SizedBox(height: 3),
      Text(subtitle, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
    ],
  );
}

class _EmptyActivityState extends StatelessWidget {
  const _EmptyActivityState({required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 30, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 5),
              Text(message, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          )),
        ],
      ),
    ),
  );
}

class _ActivityDraftCard extends StatelessWidget {
  const _ActivityDraftCard({
    required this.event,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final ActivityEvent event;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final missingDetails = <String>[
      if (event.venue.trim().isEmpty) '详细地点',
      if (event.description.trim().isEmpty) '活动介绍',
      if (event.registrationRules.trim().isEmpty) '报名规则',
      if (event.registrationDeadline == null) '报名截止时间',
      if (event.requirements.trim().isEmpty) '参与要求',
    ];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (event.coverImageBase64 != null)
              AspectRatio(
                aspectRatio: 16 / 7,
                child: Image.memory(
                  _decodeCoverImage(event.coverImageBase64!) ?? Uint8List(0),
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: theme.colorScheme.surfaceContainerHighest,
                    alignment: Alignment.center,
                    child: const Icon(Icons.broken_image_outlined, size: 30),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (event.coverImageBase64 == null) ...[
                    CircleAvatar(
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Icon(Icons.edit_calendar_outlined,
                        color: theme.colorScheme.onPrimaryContainer),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(event.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          )),
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(event.category),
                              padding: EdgeInsets.zero,
                            ),
                            const Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: Icon(Icons.edit_note, size: 15),
                              label: Text('本机草稿'),
                              padding: EdgeInsets.zero,
                            ),
                          ],
                        ),
                        if (missingDetails.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            '资料待完善：${missingDetails.join('、')}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ] else ...[
                          const SizedBox(height: 2),
                          Text(
                            '基础活动资料已填写',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 5),
                        _DraftMetadataLine(
                          icon: Icons.schedule_outlined,
                          text: _dateTimeText(event.startAt),
                        ),
                        const SizedBox(height: 4),
                        _DraftMetadataLine(
                          icon: Icons.location_on_outlined,
                          text: [event.city, event.venue]
                              .where((part) => part.trim().isNotEmpty)
                              .join(' · ').isEmpty
                              ? '地点暂未填写'
                              : [event.city, event.venue]
                                  .where((part) => part.trim().isNotEmpty)
                                  .join(' · '),
                        ),
                        const SizedBox(height: 4),
                        _DraftMetadataLine(
                          icon: Icons.groups_outlined,
                          text: event.organizerName.isEmpty
                              ? '主办方暂未填写'
                              : event.organizerName,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: '草稿操作',
                    onSelected: (value) {
                      if (value == 'edit') onEdit();
                      if (value == 'delete') onDelete();
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                          dense: true,
                          leading: Icon(Icons.edit_outlined),
                          title: Text('编辑草稿'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          dense: true,
                          leading: Icon(Icons.delete_outline),
                          title: Text('删除草稿'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DraftMetadataLine extends StatelessWidget {
  const _DraftMetadataLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 15, color: Theme.of(context).colorScheme.onSurfaceVariant),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    ],
  );
}

class _ActivityDraftDetailPage extends StatelessWidget {
  const _ActivityDraftDetailPage({required this.event, required this.onEdit});

  final ActivityEvent event;
  final VoidCallback onEdit;

  String get _statusLabel {
    switch (event.status) {
      case ActivityEventStatus.draft: return '本机草稿';
      case ActivityEventStatus.pendingReview: return '待审核';
      case ActivityEventStatus.published: return '已发布';
      case ActivityEventStatus.ongoing: return '进行中';
      case ActivityEventStatus.completed: return '已结束';
      case ActivityEventStatus.rejected: return '审核未通过';
      case ActivityEventStatus.cancelled: return '已取消';
      case ActivityEventStatus.postponed: return '已延期';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final location = [event.region, event.city, event.venue]
        .where((part) => part.trim().isNotEmpty).join(' · ');
    return Scaffold(
      appBar: AppBar(
        title: const Text('活动详情'),
        actions: [
          IconButton(tooltip: '编辑草稿', onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (event.coverImageBase64 != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.memory(
                  _decodeCoverImage(event.coverImageBase64!) ?? Uint8List(0),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: theme.colorScheme.surfaceContainerHighest,
                    alignment: Alignment.center,
                    child: const Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
            ),
          Text(
            event.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text(event.category)),
              Chip(label: Text(_statusLabel)),
            ],
          ),
          const Divider(height: 24),
          _ActivityPreviewRow(
            icon: Icons.schedule_outlined,
            label: '活动时间',
            value: '${_dateTimeText(event.startAt)}\n至 ${_dateTimeText(event.endAt)}',
          ),
          _ActivityPreviewRow(
            icon: Icons.location_on_outlined,
            label: '活动地点',
            value: location.isEmpty ? '暂未填写' : location,
          ),
          _ActivityPreviewRow(
            icon: Icons.groups_outlined,
            label: '主办方',
            value: event.organizerName,
          ),
          _ActivityPreviewRow(
            icon: Icons.event_busy_outlined,
            label: '报名截止',
            value: event.registrationDeadline == null
                ? '暂未设置'
                : _dateTimeText(event.registrationDeadline!),
          ),
          _ActivityPreviewRow(
            icon: Icons.people_outline,
            label: '人数上限',
            value: event.capacity?.toString() ?? '暂未设置',
          ),
          _ActivityPreviewRow(
            icon: Icons.rule_outlined,
            label: '报名规则',
            value: event.registrationRules,
          ),
          _ActivityPreviewRow(
            icon: Icons.fact_check_outlined,
            label: '参与要求',
            value: event.requirements,
          ),
          _ActivityPreviewRow(
            icon: Icons.contact_support_outlined,
            label: '联系方式',
            value: event.contactInfo,
          ),
          const SizedBox(height: 8),
          const Text('活动介绍', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(event.description.trim().isEmpty ? '暂未填写' : event.description),
          const SizedBox(height: 20),
          const Text(
            '此记录保存在当前设备中。它尚未公开发布、通过审核或开放报名。',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

String _dateText(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

String _timeText(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

String _dateTimeText(DateTime value) => '${_dateText(value)} ${_timeText(value)}';
