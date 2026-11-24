import 'package:flutter/material.dart';
import 'package:senior_course_app/core/api/api_client.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/models/course.dart';

class CourseHistoryDialog extends StatefulWidget {
  const CourseHistoryDialog({
    required this.api,
    required this.course,
    super.key,
  });

  final ApiClient api;
  final Course course;

  @override
  State<CourseHistoryDialog> createState() => _CourseHistoryDialogState();
}

class _CourseHistoryDialogState extends State<CourseHistoryDialog> {
  static const _fieldLabels = <String, String>{
    'title': '課程名稱',
    'category': '分類',
    'instructorName': '講師',
    'locationOrLink': '地點/連結',
    'isOnline': '線上課程',
    'capacity': '名額上限',
    'priceTwd': '費用 NT\$',
    'scheduleType': '上課頻率',
    'recurrenceDays': '每週星期',
    'seriesEndDate': '結業日期',
    'totalSessions': '總堂數',
    'status': '狀態',
    'description': '課程介紹',
  };

  List<CourseHistoryEvent> _events = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.api.fetchCourseHistory(widget.course.id);
      if (mounted) {
        setState(() => _events = list);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        '課程歷程紀錄（第 ${widget.course.revisionNumber} 版）：${widget.course.title}',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 620,
        height: 460,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : _events.isEmpty
                    ? const Center(
                        child: Text(
                          '尚無歷程紀錄。',
                          style: TextStyle(fontSize: 17),
                        ),
                      )
                    : ListView.separated(
                        itemCount: _events.length,
                        separatorBuilder: (_, __) => const Divider(height: 20),
                        itemBuilder: (context, index) {
                          final ev = _events[index];
                          final (label, bg, fg) = switch (ev.action) {
                            'submitted' => (
                                '首次上傳送審',
                                SeniorTheme.enrolledBg,
                                SeniorTheme.enrolledFg,
                              ),
                            'resubmitted' => (
                                '修改後重新送審',
                                SeniorTheme.enrolledBg,
                                SeniorTheme.enrolledFg,
                              ),
                            'approved' => (
                                '審核通過發布',
                                SeniorTheme.availableBg,
                                SeniorTheme.availableFg,
                              ),
                            'needs_revision' => (
                                '退回要求修改',
                                SeniorTheme.warningBg,
                                SeniorTheme.warningFg,
                              ),
                            'rejected' => (
                                '退件拒絕上架',
                                SeniorTheme.dangerBg,
                                SeniorTheme.dangerFg,
                              ),
                            'cancelled' => (
                                '取消課程',
                                SeniorTheme.dangerBg,
                                SeniorTheme.dangerFg,
                              ),
                            _ => (
                                '編輯內容',
                                SeniorTheme.fullBg,
                                SeniorTheme.fullFg,
                              ),
                          };

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: bg,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: fg,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: SeniorTheme.background,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '第 ${ev.revisionNumber} 版',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: SeniorTheme.inkSecondary,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    DateFormatters.fullDateTime(ev.createdAt),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: SeniorTheme.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              if (ev.actorEmail != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '操作者：${ev.actorName ?? ""} (${ev.actorEmail})',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: SeniorTheme.inkSecondary,
                                  ),
                                ),
                              ],
                              if (ev.notes != null && ev.notes!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: bg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '意見：${ev.notes!}',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: fg,
                                    ),
                                  ),
                                ),
                              ],
                              if (ev.changes != null &&
                                  ev.changes!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: SeniorTheme.background,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: ev.changes!.entries.map((entry) {
                                      final fieldLabel =
                                          _fieldLabels[entry.key] ?? entry.key;
                                      final val = entry.value;
                                      final from = val is Map
                                          ? (val['from'] ?? '—')
                                          : '—';
                                      final to = val is Map
                                          ? (val['to'] ?? '—')
                                          : val;
                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 3),
                                        child: Text(
                                          '• $fieldLabel：$from  →  $to',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: SeniorTheme.ink,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('重新整理', style: TextStyle(fontSize: 16)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('關閉'),
        ),
      ],
    );
  }
}
