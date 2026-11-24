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

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _instructorCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _capacityCtrl;
  late final TextEditingController _coverUrlCtrl;

  late String _category;
  late bool _isOnline;
  late String _status;
  late DateTime _startLocal;
  late DateTime _endLocal;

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
    _coverUrlCtrl = TextEditingController(text: e?.coverImageUrl ?? '');

    _category =
        (e != null && _categories.contains(e.category)) ? e.category : _categories.first;
    _isOnline = e?.isOnline ?? false;
    _status = e?.status ?? 'pending_review';

    final nextWeek = DateTime.now().add(const Duration(days: 7));
    final defaultStart = DateTime(
      nextWeek.year,
      nextWeek.month,
      nextWeek.day,
      9,
      30,
    );
    _startLocal = e?.startTime.toLocal() ?? defaultStart;
    _endLocal = e?.endTime.toLocal() ?? defaultStart.add(const Duration(hours: 2));
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _instructorCtrl.dispose();
    _locationCtrl.dispose();
    _capacityCtrl.dispose();
    _coverUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime({required bool isStart}) async {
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_endLocal.isAfter(_startLocal)) {
      setState(() => _error = '結束時間必須晚於開始時間。');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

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
      'capacity': int.parse(_capacityCtrl.text.trim()),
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

    return AlertDialog(
      title: Text(isEdit ? '編輯課程' : '上傳新課程'),
      content: SizedBox(
        width: 560,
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
                          : SeniorTheme.enrolledBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '審核回饋：${widget.existing!.reviewNotes!}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: widget.existing!.isRejected
                            ? SeniorTheme.dangerFg
                            : SeniorTheme.enrolledFg,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (!isEdit) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SeniorTheme.enrolledBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      '上傳後課程會先進入「待審核」狀態（用戶端尚看不到），審核通過後才會公開發布。',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: SeniorTheme.enrolledFg,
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
                      style: const TextStyle(color: SeniorTheme.dangerFg),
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
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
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
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _instructorCtrl,
                        decoration: const InputDecoration(labelText: '講師姓名 *'),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? '請輸入講師姓名' : null,
                      ),
                    ),
                    const SizedBox(width: 14),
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
                  ],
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
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _pickDateTime(isStart: true),
                      icon: const Icon(Icons.calendar_today_rounded),
                      label: Text(
                        '開始：${DateFormatters.fullDateTime(_startLocal.toUtc())}',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _pickDateTime(isStart: false),
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text(
                        '結束：${DateFormatters.fullDateTime(_endLocal.toUtc())}',
                      ),
                    ),
                  ],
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
          child: Text(_saving ? '上傳中...' : (isEdit ? '儲存變更' : '上傳並送審')),
        ),
      ],
    );
  }
}
