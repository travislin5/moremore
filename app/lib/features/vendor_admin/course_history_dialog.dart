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
    'isFeatured': '精選推薦',
    'scheduleType': '上課頻率',
    'recurrenceDays': '每週星期',
    'seriesEndDate': '結業日期',
    'totalSessions': '總堂數',
    'status': '狀態',
    'description': '課程介紹',
  };

  List<CourseHistoryEvent> _events = [];
  bool _loading = true;
  bool _ascending = true; // Chronological order (oldest -> newest) by default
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
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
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
    final displayed = _ascending ? _events : _events.reversed.toList();

    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '課程歷程紀錄（第 ${widget.course.revisionNumber} 版）',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                widget.course.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: SeniorTheme.inkSecondary,
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _ascending = !_ascending),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 34),
                ),
                icon: Icon(
                  _ascending
                      ? Icons.arrow_downward_rounded
                      : Icons.arrow_upward_rounded,
                  size: 16,
                ),
                label: Text(
                  _ascending ? '由舊到新（時間軸）' : '由新到舊',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      content: SizedBox(
        width: 620,
        height: 460,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : displayed.isEmpty
                    ? const Center(
                        child: Text(
                          '尚無歷程紀錄。',
                          style: TextStyle(fontSize: 17),
                        ),
                      )
                    : ListView.builder(
                        itemCount: displayed.length,
                        itemBuilder: (context, index) {
                          final ev = displayed[index];
                          final isLast = index == displayed.length - 1;
                          final stepNumber = _ascending
                              ? index + 1
                              : displayed.length - index;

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

                          final notePrefix = (ev.action == 'needs_revision' ||
                                  ev.action == 'rejected' ||
                                  ev.action == 'approved')
                              ? '審核意見：'
                              : '變更說明：';

                          return IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Chronological timeline indicator column
                                SizedBox(
                                  width: 30,
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 24,
                                        height: 24,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: bg,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: fg,
                                            width: 1.8,
                                          ),
                                        ),
                                        child: Text(
                                          '$stepNumber',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: fg,
                                          ),
                                        ),
                                      ),
                                      if (!isLast)
                                        Expanded(
                                          child: Container(
                                            width: 2,
                                            margin: const EdgeInsets.symmetric(
                                              vertical: 4,
                                            ),
                                            color: SeniorTheme.border,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      bottom: isLast ? 4 : 20,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: bg,
                                                borderRadius:
                                                    BorderRadius.circular(999),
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
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: SeniorTheme.background,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                '第 ${ev.revisionNumber} 版',
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      SeniorTheme.inkSecondary,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              DateFormatters.fullDateTime(
                                                ev.createdAt,
                                              ),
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
                                        if (ev.notes != null &&
                                            ev.notes!.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: bg,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '$notePrefix${ev.notes!}',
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
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: ev.changes!.entries
                                                  .map((entry) {
                                                final fieldLabel =
                                                    _fieldLabels[entry.key] ??
                                                        entry.key;
                                                final val = entry.value;
                                                final from = val is Map
                                                    ? (val['from'] ?? '—')
                                                    : '—';
                                                final to = val is Map
                                                    ? (val['to'] ?? '—')
                                                    : val;
                                                return Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    bottom: 3,
                                                  ),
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
                                    ),
                                  ),
                                ),
                              ],
                            ),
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
