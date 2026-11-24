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
  late String _status;
  late String _scheduleType; // single | recurring
  late Set<int> _recurrenceDays; // 1=Mon..7=Sun

  late DateTime _startLocal;
  late DateTime _endLocal;
  late DateTime _seriesEndLocal;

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

  int _previewSessionCount() {
    if (_scheduleType != 'recurring' || _recurrenceDays.isEmpty) return 1;
    final startDay = DateTime(_startLocal.year, _startLocal.month, _startLocal.day);
    final endDay =
        DateTime(_seriesEndLocal.year, _seriesEndLocal.month, _seriesEndLocal.day);
    if (endDay.isBefore(startDay)) return 0;

    var count = 0;
    var cursor = startDay;
    while (!cursor.isAfter(endDay) && count <= 105) {
      if (_recurrenceDays.contains(cursor.weekday)) {
        count++;
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return count;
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

    if (_scheduleType == 'recurring') {
      if (_recurrenceDays.isEmpty) {
        setState(() => _error = '請至少選擇一個每週上課星期。');
        return;
      }
      final count = _previewSessionCount();
      if (count <= 0) {
        setState(() => _error = '所選開課與結業日期之間沒有符合星期的上課日。');
        return;
      }
      if (count > 104) {
        setState(() => _error = '單一期課最多 104 堂，請縮短日期區間。');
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
      },
      'capacity': int.parse(_capacityCtrl.text.trim()),
      'priceTwd': int.parse(_priceCtrl.text.trim()),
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
    final previewCount = _previewSessionCount();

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
                                    '${DateFormatters.formatDateSlash(_seriesEndLocal)}（共 $previewCount 堂）'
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
