import 'package:flutter/material.dart';
import 'package:senior_course_app/core/api/api_client.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/models/course.dart';

/// Admin modal for managing individual dates of a recurring course:
/// mark specific dates as skipped/cancelled (e.g. holidays, weather) with an
/// optional reason, or restore them back to scheduled.
class CourseSessionsDialog extends StatefulWidget {
  const CourseSessionsDialog({
    required this.api,
    required this.course,
    super.key,
  });

  final ApiClient api;
  final Course course;

  @override
  State<CourseSessionsDialog> createState() => _CourseSessionsDialogState();
}

class _CourseSessionsDialogState extends State<CourseSessionsDialog> {
  Course? _course;
  bool _loading = true;
  String? _busySessionId;
  String? _error;
  bool _changed = false;

  static const _presetReasons = [
    '國定假日停課',
    '颱風 / 天候停課',
    '場地維護暫停',
    '講師請假停課',
  ];

  @override
  void initState() {
    super.initState();
    _loadCourse();
  }

  Future<void> _loadCourse() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await widget.api.fetchCourseDetail(widget.course.id);
      if (mounted) {
        setState(() => _course = detail);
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

  Future<void> _promptCancelSession(CourseSession session) async {
    final noteCtrl = TextEditingController(text: session.note ?? '國定假日停課');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: Text('將第 ${session.sessionNumber} 堂設為停課？'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    DateFormatters.seniorCompactSchedule(
                      session.startTime,
                      session.endTime,
                    ),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: SeniorTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '選擇停課原因（可點選或自行輸入，學員將在課程頁看到）',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: SeniorTheme.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _presetReasons.map((reason) {
                      final active = noteCtrl.text.trim() == reason;
                      return ActionChip(
                        label: Text(
                          reason,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: active
                                ? Colors.white
                                : SeniorTheme.primaryDark,
                          ),
                        ),
                        backgroundColor: active
                            ? SeniorTheme.primary
                            : SeniorTheme.primarySoft,
                        side: BorderSide.none,
                        onPressed: () {
                          setLocal(() => noteCtrl.text = reason);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLength: 60,
                    decoration: const InputDecoration(
                      labelText: '自訂原因（選填）',
                      hintText: '例如：端午節連假停課',
                    ),
                    onChanged: (_) => setLocal(() {}),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('取消'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: SeniorTheme.dangerFg,
                  minimumSize: const Size(110, 46),
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('確認停課'),
              ),
            ],
          ),
        );
      },
    );

    final noteText = noteCtrl.text.trim();
    noteCtrl.dispose();

    if (confirmed != true || !mounted) return;
    await _updateSession(
      session,
      status: 'cancelled',
      note: noteText.isEmpty ? null : noteText,
    );
  }

  Future<void> _updateSession(
    CourseSession session, {
    required String status,
    String? note,
  }) async {
    setState(() {
      _busySessionId = session.id;
      _error = null;
    });
    try {
      final updated = await widget.api.updateCourseSession(
        courseId: widget.course.id,
        sessionId: session.id,
        status: status,
        note: note,
      );
      if (mounted) {
        setState(() {
          _course = updated;
          _changed = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busySessionId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessions = _course?.sessions ?? const [];
    final cancelledCount = sessions.where((s) => s.isCancelled).length;
    final activeCount = sessions.length - cancelledCount;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_changed);
        }
      },
      child: AlertDialog(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '堂次與停課管理',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              widget.course.title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: SeniorTheme.inkSecondary,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 600,
          height: 500,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: SeniorTheme.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '排定 ${sessions.length} 堂：正常上課 $activeCount 堂'
                            '${cancelledCount > 0 ? "・停課 $cancelledCount 天" : ""}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: SeniorTheme.primaryDark,
                            ),
                          ),
                          const Text(
                            '停課日期會即時顯示在學員課程頁',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: SeniorTheme.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: SeniorTheme.dangerBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: SeniorTheme.dangerFg,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Expanded(
                      child: sessions.isEmpty
                          ? const Center(
                              child: Text(
                                '此課程尚無期課堂次紀錄。',
                                style: TextStyle(
                                  fontSize: 17,
                                  color: SeniorTheme.inkSecondary,
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: sessions.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final s = sessions[index];
                                final busy = _busySessionId == s.id;
                                final cancelled = s.isCancelled;

                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                    horizontal: 4,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: cancelled
                                              ? SeniorTheme.dangerBg
                                              : SeniorTheme.primarySoft,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '第 ${s.sessionNumber} 堂',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: cancelled
                                                ? SeniorTheme.dangerFg
                                                : SeniorTheme.primaryDark,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              DateFormatters
                                                  .seniorCompactSchedule(
                                                s.startTime,
                                                s.endTime,
                                              ),
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                color: cancelled
                                                    ? SeniorTheme.inkSecondary
                                                    : SeniorTheme.ink,
                                                decoration: cancelled
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              cancelled
                                                  ? '停課${(s.note != null && s.note!.isNotEmpty) ? "：${s.note}" : ""}'
                                                  : '正常上課',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: cancelled
                                                    ? SeniorTheme.dangerFg
                                                    : const Color(0xFF2E7D5B),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      if (busy)
                                        const SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                      else if (cancelled)
                                        OutlinedButton(
                                          onPressed: () => _updateSession(
                                            s,
                                            status: 'scheduled',
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(92, 40),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                            foregroundColor:
                                                const Color(0xFF2E7D5B),
                                            side: const BorderSide(
                                              color: Color(0xFF2E7D5B),
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          child: const Text('恢復上課'),
                                        )
                                      else
                                        OutlinedButton(
                                          onPressed: () =>
                                              _promptCancelSession(s),
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(92, 40),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                            foregroundColor:
                                                SeniorTheme.dangerFg,
                                            side: BorderSide(
                                              color: SeniorTheme.dangerFg
                                                  .withValues(alpha: 0.5),
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          child: const Text('設為停課'),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(_changed),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(100, 46),
            ),
            child: const Text('完成'),
          ),
        ],
      ),
    );
  }
}
