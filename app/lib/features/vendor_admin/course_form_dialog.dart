import 'package:flutter/material.dart';
import 'package:senior_course_app/core/api/api_client.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/models/course.dart';

class CourseFormDialog extends StatefulWidget {
  const CourseFormDialog({
    required this.api,
    this.existing,
    super.key,
  });

  final ApiClient api;
  final Course? existing;

  @override
  State<CourseFormDialog> createState() => _CourseFormDialogState();
}

class _CourseFormDialogState extends State<CourseFormDialog> {
  static const _categories = ['數位科技', '運動保健', '藝文手作', '生活保健'];
  static const _weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];
  static const _skipPresetReasons = [
    '國定假日',
    '場地維護',
    '講師請假',
    '颱風 / 天候',
    '社區活動暫停',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _instructorCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _capacityCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _coverUrlCtrl;

  late String _category;
  late bool _isOnline;
  late bool _isFeatured;
  late String _status;
  late String _scheduleType; // single | recurring
  late Set<int> _recurrenceDays; // 1=Mon..7=Sun

  late DateTime _startLocal;
  late DateTime _endLocal;
  late DateTime _seriesEndLocal;

  /// Map of ISO date (`YYYY-MM-DD`) -> per-date skip reason note.
  final Map<String, String> _skippedDates = {};

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _instructorCtrl = TextEditingController(text: e?.instructorName ?? '');
    _locationCtrl = TextEditingController(text: e?.locationOrLink ?? '');
    _capacityCtrl = TextEditingController(text: '${e?.capacity ?? 20}');
    _priceCtrl = TextEditingController(text: '${e?.priceTwd ?? 0}');
    _coverUrlCtrl = TextEditingController(text: e?.coverImageUrl ?? '');

    _category = (e != null && _categories.contains(e.category))
        ? e.category
        : _categories.first;
    _isOnline = e?.isOnline ?? false;
    _isFeatured = e?.isFeatured ?? false;
    // Editing a `needs_revision` course automatically resubmits it to `pending_review`.
    _status = (e == null || e.isNeedsRevision) ? 'pending_review' : e.status;
    _scheduleType = e?.scheduleType ?? 'single';

    final nextWeek = DateTime.now().add(const Duration(days: 7));
    final defaultStart = DateTime(
      nextWeek.year,
      nextWeek.month,
      nextWeek.day,
      9,
      30,
    );
    _startLocal = e?.startTime.toLocal() ?? defaultStart;
    _endLocal =
        e?.endTime.toLocal() ?? defaultStart.add(const Duration(hours: 2));

    if (e != null && e.recurrenceDays.isNotEmpty) {
      _recurrenceDays = e.recurrenceDays.toSet();
    } else {
      _recurrenceDays = {_startLocal.weekday};
    }

    if (e?.seriesEndDate != null && e!.seriesEndDate!.isNotEmpty) {
      _seriesEndLocal = DateTime.tryParse(e.seriesEndDate!) ??
          _startLocal.add(const Duration(days: 84));
    } else {
      _seriesEndLocal = _startLocal.add(const Duration(days: 84)); // ~12 weeks
    }

    if (e != null && e.isRecurring) {
      _loadExistingSkippedDates(e.id);
    }
  }

  Future<void> _loadExistingSkippedDates(String courseId) async {
    try {
      final detail = await widget.api.fetchCourseDetail(courseId);
      if (!mounted) return;
      final loaded = <String, String>{};
      for (final s in detail.sessions) {
        if (s.isCancelled) {
          final local = s.startTime.toLocal();
          final iso = DateFormatters.formatIsoDate(local);
          loaded[iso] = (s.note ?? '').trim();
        }
      }
      if (loaded.isNotEmpty) {
        setState(() => _skippedDates.addAll(loaded));
      }
    } catch (_) {
      // Non-blocking: admin can still toggle dates freely.
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _instructorCtrl.dispose();
    _locationCtrl.dispose();
    _capacityCtrl.dispose();
    _priceCtrl.dispose();
    _coverUrlCtrl.dispose();
    super.dispose();
  }

  List<DateTime> _previewDates() {
    if (_scheduleType != 'recurring' || _recurrenceDays.isEmpty) return [];
    final startDay =
        DateTime(_startLocal.year, _startLocal.month, _startLocal.day);
    final endDay = DateTime(
      _seriesEndLocal.year,
      _seriesEndLocal.month,
      _seriesEndLocal.day,
    );
    if (endDay.isBefore(startDay)) return [];

    final dates = <DateTime>[];
    var cursor = startDay;
    while (!cursor.isAfter(endDay) && dates.length <= 105) {
      if (_recurrenceDays.contains(cursor.weekday)) {
        dates.add(cursor);
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return dates;
  }

  Future<void> _editSkippedDate(DateTime date) async {
    final iso = DateFormatters.formatIsoDate(date);
    final isCurrentlySkipped = _skippedDates.containsKey(iso);
    final wd = _weekdayLabels[date.weekday - 1];
    final dateLabel = '${date.year}/${date.month}/${date.day} (週$wd)';
    final reasonCtrl = TextEditingController(
      text: isCurrentlySkipped ? (_skippedDates[iso] ?? '') : '',
    );

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            isCurrentlySkipped ? '編輯停課原因' : '設定停課日期',
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  dateLabel,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: SeniorTheme.ink,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  '選擇停課原因（可點選或自行輸入）',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: SeniorTheme.inkSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _skipPresetReasons.map((preset) {
                    final active = reasonCtrl.text.trim() == preset;
                    return ActionChip(
                      label: Text(
                        preset,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.white : SeniorTheme.primaryDark,
                        ),
                      ),
                      backgroundColor: active
                          ? SeniorTheme.primary
                          : SeniorTheme.primarySoft,
                      side: BorderSide.none,
                      onPressed: () {
                        setLocal(() => reasonCtrl.text = preset);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: '停課原因（選填，學員將看到此說明）',
                    hintText: '例如：場地借用、講師請假、清明連假',
                  ),
                  onChanged: (_) => setLocal(() {}),
                ),
              ],
            ),
          ),
          actions: [
            if (isCurrentlySkipped)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF2E7D5B),
                ),
                onPressed: () => Navigator.of(ctx).pop('restore'),
                child: const Text('恢復正常上課'),
              ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: SeniorTheme.dangerFg,
                minimumSize: const Size(110, 44),
              ),
              onPressed: () => Navigator.of(ctx).pop('skip'),
              child: Text(isCurrentlySkipped ? '更新原因' : '確認停課'),
            ),
          ],
        ),
      ),
    );

    final trimmedReason = reasonCtrl.text.trim();
    reasonCtrl.dispose();

    if (!mounted || action == null) return;
    setState(() {
      if (action == 'restore') {
        _skippedDates.remove(iso);
      } else if (action == 'skip') {
        _skippedDates[iso] = trimmedReason;
      }
    });
  }

  Future<void> _pickSingleDateTime({required bool isStart}) async {
    final current = isStart ? _startLocal : _endLocal;
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2025),
      lastDate: DateTime(2032),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;

    final combined = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );

    setState(() {
      if (isStart) {
        _startLocal = combined;
        if (!_endLocal.isAfter(_startLocal)) {
          _endLocal = _startLocal.add(const Duration(hours: 2));
        }
      } else {
        _endLocal = combined;
      }
    });
  }

  Future<void> _pickRecurringDate({required bool isStart}) async {
    final current = isStart ? _startLocal : _seriesEndLocal;
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2025),
      lastDate: DateTime(2032),
    );
    if (date == null || !mounted) return;

    setState(() {
      if (isStart) {
        _startLocal = DateTime(
          date.year,
          date.month,
          date.day,
          _startLocal.hour,
          _startLocal.minute,
        );
        _endLocal = DateTime(
          date.year,
          date.month,
          date.day,
          _endLocal.hour,
          _endLocal.minute,
        );
        if (!_endLocal.isAfter(_startLocal)) {
          _endLocal = _startLocal.add(const Duration(hours: 2));
        }
        if (_seriesEndLocal.isBefore(_startLocal)) {
          _seriesEndLocal = _startLocal.add(const Duration(days: 84));
        }
      } else {
        _seriesEndLocal = date;
      }
    });
  }

  Future<void> _pickRecurringTime({required bool isStart}) async {
    final current = isStart ? _startLocal : _endLocal;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;

    setState(() {
      if (isStart) {
        _startLocal = DateTime(
          _startLocal.year,
          _startLocal.month,
          _startLocal.day,
          time.hour,
          time.minute,
        );
        if (!_endLocal.isAfter(_startLocal)) {
          _endLocal = _startLocal.add(const Duration(hours: 2));
        }
      } else {
        _endLocal = DateTime(
          _startLocal.year,
          _startLocal.month,
          _startLocal.day,
          time.hour,
          time.minute,
        );
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_endLocal.isAfter(_startLocal)) {
      setState(() => _error = '結束時間必須晚於開始時間。');
      return;
    }

    List<Map<String, String>> skippedPayload = const [];
    if (_scheduleType == 'recurring') {
      if (_recurrenceDays.isEmpty) {
        setState(() => _error = '請至少選擇一個每週上課星期。');
        return;
      }
      final dates = _previewDates();
      if (dates.isEmpty) {
        setState(() => _error = '所選開課與結業日期之間沒有符合星期的上課日。');
        return;
      }
      if (dates.length > 104) {
        setState(() => _error = '單一期課最多 104 堂，請縮短日期區間。');
        return;
      }
      final validIsoDates =
          dates.map(DateFormatters.formatIsoDate).toSet();
      skippedPayload = _skippedDates.entries
          .where((e) => validIsoDates.contains(e.key))
          .map((e) => {'date': e.key, 'note': e.value})
          .toList();
      if (skippedPayload.length >= dates.length) {
        setState(() => _error = '至少須保留 1 堂正常上課日期，不可全部設為停課。');
        return;
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final sortedDays = _recurrenceDays.toList()..sort();

    final payload = {
      'title': _titleCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'category': _category,
      'instructorName': _instructorCtrl.text.trim(),
      'coverImageUrl': _coverUrlCtrl.text.trim(),
      'locationOrLink': _locationCtrl.text.trim(),
      'isOnline': _isOnline,
      'startTime': _startLocal.toUtc().toIso8601String(),
      'endTime': _endLocal.toUtc().toIso8601String(),
      'scheduleType': _scheduleType,
      if (_scheduleType == 'recurring') ...{
        'recurrenceDays': sortedDays,
        'seriesEndDate': DateFormatters.formatIsoDate(_seriesEndLocal),
        'timezoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
        'skippedDates': skippedPayload,
      },
      'capacity': int.parse(_capacityCtrl.text.trim()),
      'priceTwd': int.parse(_priceCtrl.text.trim()),
      'isFeatured': _isFeatured,
      'status': _status,
    };

    try {
      if (widget.existing == null) {
        await widget.api.createCourse(payload);
      } else {
        await widget.api.updateCourse(widget.existing!.id, payload);
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final isResubmitting = widget.existing?.isNeedsRevision ?? false;
    final previewDates = _previewDates();
    final previewCount = previewDates.length;
    final validIsoSet =
        previewDates.map(DateFormatters.formatIsoDate).toSet();
    final activeSkippedCount =
        _skippedDates.keys.where(validIsoSet.contains).length;
    final activeSessionCount = previewCount - activeSkippedCount;

    return AlertDialog(
      title: Text(
        isResubmitting ? '修改並重新送審' : (isEdit ? '編輯課程' : '上傳新課程'),
      ),
      content: SizedBox(
        width: 580,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isEdit &&
                    (widget.existing!.isNeedsRevision ||
                        widget.existing!.isRejected) &&
                    widget.existing?.reviewNotes != null &&
                    widget.existing!.reviewNotes!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: widget.existing!.isRejected
                          ? SeniorTheme.dangerBg
                          : SeniorTheme.warningBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '審核回饋：${widget.existing!.reviewNotes!}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: widget.existing!.isRejected
                            ? SeniorTheme.dangerFg
                            : SeniorTheme.warningFg,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (!isEdit) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SeniorTheme.warningBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      '上傳後課程會先進入「待審核」狀態（用戶端尚看不到），審核通過後才會公開發布。',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: SeniorTheme.warningFg,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SeniorTheme.dangerBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: SeniorTheme.dangerFg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(labelText: '課程名稱 *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? '請輸入課程名稱' : null,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _category,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: '課程分類'),
                        items: _categories
                            .map((c) =>
                                DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _category = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _status,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: '課程狀態'),
                        items: isEdit
                            ? const [
                                DropdownMenuItem(
                                    value: 'pending_review',
                                    child: Text('待審核（重新送審）')),
                                DropdownMenuItem(
                                    value: 'needs_revision',
                                    child: Text('需修改')),
                                DropdownMenuItem(
                                    value: 'published', child: Text('已審核發布')),
                                DropdownMenuItem(
                                    value: 'rejected', child: Text('已退件')),
                                DropdownMenuItem(
                                    value: 'draft', child: Text('草稿')),
                                DropdownMenuItem(
                                    value: 'cancelled', child: Text('已取消')),
                              ]
                            : const [
                                DropdownMenuItem(
                                    value: 'pending_review',
                                    child: Text('送交審核（待審核）')),
                                DropdownMenuItem(
                                    value: 'draft', child: Text('暫存草稿')),
                              ],
                        onChanged: (v) {
                          if (v != null) setState(() => _status = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _instructorCtrl,
                  decoration: const InputDecoration(labelText: '講師姓名 *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? '請輸入講師姓名' : null,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _capacityCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: '名額上限 *'),
                        validator: (v) {
                          final n = int.tryParse(v ?? '');
                          if (n == null || n <= 0) return '須大於 0';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: TextFormField(
                        controller: _priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '費用 NT\$（0=免費）',
                        ),
                        validator: (v) {
                          final n = int.tryParse(v ?? '');
                          if (n == null || n < 0) return '不可為負數';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Schedule Type Selector: Single vs Seasonal Recurring
                const Text(
                  '上課頻率',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: SeniorTheme.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _TypeToggleButton(
                        label: '單次課程',
                        selected: _scheduleType == 'single',
                        onTap: () => setState(() => _scheduleType = 'single'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TypeToggleButton(
                        label: '期課（每週固定）',
                        selected: _scheduleType == 'recurring',
                        onTap: () =>
                            setState(() => _scheduleType = 'recurring'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_scheduleType == 'single')
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pickSingleDateTime(isStart: true),
                        icon: const Icon(Icons.calendar_today_rounded),
                        label: Text(
                          '開始：${DateFormatters.fullDateTime(_startLocal.toUtc())}',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pickSingleDateTime(isStart: false),
                        icon: const Icon(Icons.schedule_rounded),
                        label: Text(
                          '結束：${DateFormatters.fullDateTime(_endLocal.toUtc())}',
                        ),
                      ),
                    ],
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: SeniorTheme.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: SeniorTheme.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '每週上課星期（可複選）',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: SeniorTheme.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: List.generate(7, (idx) {
                            final dayNum = idx + 1;
                            final active = _recurrenceDays.contains(dayNum);
                            return ChoiceChip(
                              label: Text(
                                '週${_weekdayLabels[idx]}',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: active ? Colors.white : SeniorTheme.ink,
                                ),
                              ),
                              selected: active,
                              showCheckmark: false,
                              selectedColor: SeniorTheme.primary,
                              backgroundColor: SeniorTheme.surface,
                              onSelected: (_) {
                                setState(() {
                                  if (active) {
                                    _recurrenceDays.remove(dayNum);
                                  } else {
                                    _recurrenceDays.add(dayNum);
                                  }
                                });
                              },
                            );
                          }),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _pickRecurringDate(isStart: true),
                              icon: const Icon(Icons.date_range_rounded),
                              label: Text(
                                '開課日：${DateFormatters.formatDateSlash(_startLocal)}',
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _pickRecurringDate(isStart: false),
                              icon: const Icon(Icons.event_available_rounded),
                              label: Text(
                                '結業日：${DateFormatters.formatDateSlash(_seriesEndLocal)}',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _pickRecurringTime(isStart: true),
                              icon: const Icon(Icons.access_time_rounded),
                              label: Text(
                                '開始時間：${_startLocal.hour.toString().padLeft(2, '0')}:${_startLocal.minute.toString().padLeft(2, '0')}',
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _pickRecurringTime(isStart: false),
                              icon: const Icon(Icons.schedule_rounded),
                              label: Text(
                                '結束時間：${_endLocal.hour.toString().padLeft(2, '0')}:${_endLocal.minute.toString().padLeft(2, '0')}',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: previewCount > 0
                                ? SeniorTheme.availableBg
                                : SeniorTheme.dangerBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            previewCount > 0
                                ? '預覽：${DateFormatters.recurrenceDaysLabel(_recurrenceDays.toList())} '
                                    '${DateFormatters.timeRange(_startLocal.toUtc(), _endLocal.toUtc())}\n'
                                    '${DateFormatters.formatDateSlash(_startLocal)} – '
                                    '${DateFormatters.formatDateSlash(_seriesEndLocal)}'
                                    '（共 $activeSessionCount 堂上課'
                                    '${activeSkippedCount > 0 ? "・$activeSkippedCount 天停課" : ""}）'
                                : '所選日期區間內沒有符合的星期，請調整日期或星期',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: previewCount > 0
                                  ? SeniorTheme.availableFg
                                  : SeniorTheme.dangerFg,
                            ),
                          ),
                        ),
                        if (previewDates.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          const Text(
                            '停課日期設定（點擊任一日期，可自訂該日停課原因或恢復上課）',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: SeniorTheme.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 170),
                            child: SingleChildScrollView(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: previewDates.map((d) {
                                  final iso = DateFormatters.formatIsoDate(d);
                                  final isSkipped =
                                      _skippedDates.containsKey(iso);
                                  final wd = _weekdayLabels[d.weekday - 1];
                                  final label = '${d.month}/${d.day} ($wd)';
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () => _editSkippedDate(d),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSkipped
                                            ? SeniorTheme.dangerBg
                                            : SeniorTheme.surface,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: isSkipped
                                              ? SeniorTheme.dangerFg
                                              : SeniorTheme.cardBorder,
                                          width: isSkipped ? 1.4 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            isSkipped ? '$label 停課' : label,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: isSkipped
                                                  ? SeniorTheme.dangerFg
                                                  : SeniorTheme.ink,
                                              decoration: isSkipped
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                            ),
                                          ),
                                          if (isSkipped) ...[
                                            const SizedBox(width: 4),
                                            const Icon(
                                              Icons.edit_outlined,
                                              size: 14,
                                              color: SeniorTheme.dangerFg,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                          if (activeSkippedCount > 0) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: SeniorTheme.dangerBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: previewDates
                                    .where((d) => _skippedDates.containsKey(
                                        DateFormatters.formatIsoDate(d)))
                                    .map((d) {
                                  final iso = DateFormatters.formatIsoDate(d);
                                  final note = _skippedDates[iso] ?? '';
                                  final wd = _weekdayLabels[d.weekday - 1];
                                  return Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 2),
                                    child: Text(
                                      '• ${d.month}/${d.day} (週$wd) 停課'
                                      '${note.isNotEmpty ? "：$note" : ""}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: SeniorTheme.dangerFg,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('此課程為線上課程'),
                  value: _isOnline,
                  onChanged: (v) => setState(() => _isOnline = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('設為首頁精選推薦 ⭐'),
                  subtitle: const Text('開啟後將優先置頂顯示於首頁「為您推薦」'),
                  value: _isFeatured,
                  onChanged: (v) => setState(() => _isFeatured = v),
                ),
                TextFormField(
                  controller: _locationCtrl,
                  decoration: InputDecoration(
                    labelText: _isOnline ? '線上會議室連結 *' : '上課地點 *',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? '請填寫地點或連結' : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _coverUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: '封面圖片網址（選填）',
                    hintText: 'https://...',
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _descCtrl,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: '課程介紹 *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? '請輸入課程介紹' : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('取消', style: TextStyle(fontSize: 17)),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          child: Text(
            _saving
                ? '送出中...'
                : (isResubmitting
                    ? '儲存並重新送審'
                    : (isEdit ? '儲存變更' : '上傳並送審')),
          ),
        ),
      ],
    );
  }
}

class _TypeToggleButton extends StatelessWidget {
  const _TypeToggleButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? SeniorTheme.ink : SeniorTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? SeniorTheme.ink : SeniorTheme.border,
            width: 1.4,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : SeniorTheme.ink,
          ),
        ),
      ),
    );
  }
}
