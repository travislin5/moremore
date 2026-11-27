import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/features/vendor_admin/course_form_dialog.dart';
import 'package:senior_course_app/features/vendor_admin/course_history_dialog.dart';
import 'package:senior_course_app/features/vendor_admin/roster_dialog.dart';
import 'package:senior_course_app/features/vendor_admin/sessions_dialog.dart';
import 'package:senior_course_app/features/vendor_admin/verify_course_dialog.dart';
import 'package:senior_course_app/models/course.dart';

class VendorDashboardScreen extends StatefulWidget {
  const VendorDashboardScreen({
    required this.auth,
    super.key,
  });

  final AuthController auth;

  @override
  State<VendorDashboardScreen> createState() => _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends State<VendorDashboardScreen> {
  static const _statusFilters = [
    ('all', '全部'),
    ('pending_review', '待審核'),
    ('needs_revision', '需修改'),
    ('published', '已審核發布'),
    ('rejected', '已退件'),
    ('draft', '草稿'),
    ('cancelled', '已取消'),
  ];

  List<Course> _courses = [];
  String _selectedStatus = 'all';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  Future<void> _loadCourses() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.auth.api.fetchCourses(includeAll: true);
      if (mounted) {
        setState(() => _courses = list);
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

  Future<void> _openCreateOrEdit({Course? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => CourseFormDialog(
        api: widget.auth.api,
        existing: existing,
      ),
    );
    if (saved == true) {
      await _loadCourses();
      if (mounted && existing == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('課程已上傳！請點擊「進行審核」通過後，用戶端即可看到。'),
          ),
        );
      } else if (mounted && existing != null && existing.isNeedsRevision) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('修改完成！課程已重新送回「待審核」狀態。'),
            backgroundColor: SeniorTheme.primary,
          ),
        );
      }
    }
  }

  Future<void> _openVerify(Course course) async {
    final decision = await showDialog<String>(
      context: context,
      builder: (_) => VerifyCourseDialog(
        api: widget.auth.api,
        course: course,
      ),
    );
    if (decision != null) {
      await _loadCourses();
      if (mounted) {
        final message = switch (decision) {
          'needs_revision' => '已將「${course.title}」標記為「需修改」，並記錄修改建議。',
          'rejected' => '已將「${course.title}」退件拒絕上架。',
          _ => '「${course.title}」已審核通過並公開發布至用戶端！',
        };
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: decision == 'approved'
                ? SeniorTheme.primary
                : (decision == 'rejected'
                    ? SeniorTheme.dangerFg
                    : SeniorTheme.enrolledFg),
          ),
        );
      }
    }
  }

  Future<void> _openRoster(Course course) async {
    await showDialog<void>(
      context: context,
      builder: (_) => RosterDialog(
        api: widget.auth.api,
        course: course,
      ),
    );
  }

  Future<void> _openHistory(Course course) async {
    await showDialog<void>(
      context: context,
      builder: (_) => CourseHistoryDialog(
        api: widget.auth.api,
        course: course,
      ),
    );
  }

  Future<void> _openSessions(Course course) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => CourseSessionsDialog(
        api: widget.auth.api,
        course: course,
      ),
    );
    if (changed == true) {
      await _loadCourses();
    }
  }

  Future<void> _confirmCancelCourse(Course course) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('確定要取消這堂課程嗎？'),
        content: Text(
          '「${course.title}」將會標記為已取消，已報名的 ${course.enrolledCount} 位學員會在「我的課程」收到取消通知。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('返回'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: SeniorTheme.dangerFg,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('確定取消課程'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await widget.auth.api.cancelCourse(course.id);
      await _loadCourses();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已將課程標記為取消。')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: SeniorTheme.dangerFg,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount = _courses.where((c) => c.isPendingReview).length;
    final publishedCount = _courses.where((c) => c.isPublished).length;
    final totalEnrolled =
        _courses.fold<int>(0, (sum, c) => sum + c.enrolledCount);

    final filteredCourses = _selectedStatus == 'all'
        ? _courses
        : _courses.where((c) => c.status == _selectedStatus).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '課程管理後台',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: '查看公開課程頁',
            onPressed: () {
              widget.auth.markInitialAdminRedirectDone();
              Navigator.of(context).pushReplacementNamed('/');
            },
            icon: const Icon(Icons.public_rounded, size: 26),
          ),
          IconButton(
            tooltip: '重新整理',
            onPressed: _loadCourses,
            icon: const Icon(Icons.refresh_rounded, size: 26),
          ),
          TextButton.icon(
            onPressed: () async {
              await widget.auth.logout();
              if (!context.mounted) return;
              Navigator.of(context).pushReplacementNamed('/');
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('登出', style: TextStyle(fontSize: 17)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: () => _openCreateOrEdit(),
                icon: const Icon(Icons.upload_rounded),
                label: const Text('上傳課程'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  widget.auth.markInitialAdminRedirectDone();
                  Navigator.of(context).pushReplacementNamed('/');
                },
                icon: const Icon(Icons.public_rounded),
                label: const Text('查看公開課程頁'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              _StatCard(
                label: '總課程數',
                value: '${_courses.length}',
                icon: Icons.menu_book_rounded,
              ),
              _StatCard(
                label: '待審核課程',
                value: '$pendingCount',
                icon: Icons.pending_actions_rounded,
                highlight: pendingCount > 0,
                onTap: () => setState(() => _selectedStatus = 'pending_review'),
              ),
              _StatCard(
                label: '已審核發布',
                value: '$publishedCount',
                icon: Icons.verified_rounded,
              ),
              _StatCard(
                label: '總報名人次',
                value: '$totalEnrolled',
                icon: Icons.groups_rounded,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: _statusFilters.map((entry) {
              final (key, label) = entry;
              final selected = _selectedStatus == key;
              return Material(
                color: selected ? SeniorTheme.primary : SeniorTheme.surface,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => setState(() => _selectedStatus = key),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selected
                            ? SeniorTheme.primary
                            : SeniorTheme.cardBorder,
                        width: 1.2,
                      ),
                    ),
                    child: Text(
                      key == 'pending_review' && pendingCount > 0
                          ? '$label ($pendingCount)'
                          : label,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : SeniorTheme.ink,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          _buildTableArea(filteredCourses),
        ],
      ),
    );
  }

  Widget _buildTableArea(List<Course> rows) {
    if (_loading && _courses.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _loadCourses, child: const Text('重試')),
          ],
        ),
      );
    }

    if (rows.isEmpty) {
      return const Card(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text(
              '這個狀態下目前沒有課程。',
              style: TextStyle(fontSize: 18, color: SeniorTheme.inkSecondary),
            ),
          ),
        ),
      );
    }

    return Column(
      children: rows.map((course) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Builder(
                    builder: (context) {
                      final (catBg, catFg, _, _) =
                          SeniorTheme.categoryStyle(course.category);
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _StatusPill(status: course.status),
                          _MetaPill(
                            label: course.category,
                            backgroundColor: catBg,
                            foregroundColor: catFg,
                          ),
                          _MetaPill(
                            label:
                                '報名：${course.enrolledCount} / ${course.capacity} 人',
                          ),
                          _MetaPill(
                            label: course.isRecurring
                                ? '期課・共 ${course.totalSessions} 堂'
                                : '單次課程',
                          ),
                          if (course.revisionNumber > 1)
                            _MetaPill(label: '第 ${course.revisionNumber} 版'),
                          _MetaPill(
                            label: course.priceLabel,
                            backgroundColor: course.isFree
                                ? const Color(0xFF2E7D5B)
                                : const Color(0xFF4B5563),
                            foregroundColor: Colors.white,
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    course.title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: SeniorTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 20,
                    runSpacing: 6,
                    children: [
                      Text(
                        '講師：${course.instructorName}',
                        style: const TextStyle(
                          fontSize: 16,
                          color: SeniorTheme.inkSecondary,
                        ),
                      ),
                      Text(
                        '時間：${course.isRecurring ? "${DateFormatters.primaryCourseSchedule(course)}（${DateFormatters.recurringRangeLine(course) ?? ""}）" : DateFormatters.courseSchedule(course.startTime, course.endTime)}',
                        style: const TextStyle(
                          fontSize: 16,
                          color: SeniorTheme.inkSecondary,
                        ),
                      ),
                      Text(
                        '${course.isOnline ? "線上" : "地點"}：${course.locationOrLink}',
                        style: const TextStyle(
                          fontSize: 16,
                          color: SeniorTheme.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                  if ((course.isNeedsRevision || course.isRejected) &&
                      course.reviewNotes != null &&
                      course.reviewNotes!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: course.isRejected
                            ? SeniorTheme.dangerBg
                            : (course.isNeedsRevision
                                ? SeniorTheme.warningBg
                                : SeniorTheme.background),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${course.isRejected ? "退件原因" : (course.isNeedsRevision ? "修改建議" : "審核備註")}：${course.reviewNotes!}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: course.isRejected
                              ? SeniorTheme.dangerFg
                              : (course.isNeedsRevision
                                  ? SeniorTheme.warningFg
                                  : SeniorTheme.inkSecondary),
                        ),
                      ),
                    ),
                  ],
                  const Divider(height: 24),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (course.isPendingReview || course.isDraft)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(120, 46),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () => _openVerify(course),
                          icon: const Icon(Icons.fact_check_outlined, size: 22),
                          label: const Text('進行審核'),
                        ),
                      if (course.isNeedsRevision)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SeniorTheme.warningFg,
                            minimumSize: const Size(140, 46),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () => _openCreateOrEdit(existing: course),
                          icon: const Icon(Icons.edit_note_rounded, size: 22),
                          label: const Text('修改並重新送審'),
                        ),
                      if (course.isPublished ||
                          course.isCancelled ||
                          course.enrolledCount > 0)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(100, 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () => _openRoster(course),
                          icon: const Icon(Icons.people_alt_outlined, size: 20),
                          label: const Text('查看名單'),
                        ),
                      if (course.isRecurring && !course.isCancelled)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(110, 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () => _openSessions(course),
                          icon: const Icon(Icons.event_busy_rounded, size: 20),
                          label: const Text('堂次 / 停課'),
                        ),
                      if (!course.isNeedsRevision)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(88, 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () => _openCreateOrEdit(existing: course),
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          label: const Text('編輯'),
                        ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(100, 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () => _openHistory(course),
                        icon: const Icon(Icons.history_rounded, size: 20),
                        label: const Text('歷程紀錄'),
                      ),
                      if (course.isPublished)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: SeniorTheme.dangerFg,
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () => _confirmCancelCourse(course),
                          icon: const Icon(Icons.cancel_outlined, size: 20),
                          label: const Text('取消課程'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    this.highlight = false,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 225,
      child: Card(
        color: highlight ? SeniorTheme.warningBg : SeniorTheme.surface,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 36,
                  color: highlight ? SeniorTheme.warningFg : SeniorTheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight:
                              highlight ? FontWeight.w700 : FontWeight.w400,
                          color: highlight
                              ? SeniorTheme.warningFg
                              : SeniorTheme.inkSecondary,
                        ),
                      ),
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: highlight
                              ? SeniorTheme.warningFg
                              : SeniorTheme.ink,
                        ),
                      ),
                    ],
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

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    late final Color bg;
    late final Color fg;
    late final String label;

    switch (status) {
      case 'published':
        bg = SeniorTheme.availableBg;
        fg = SeniorTheme.availableFg;
        label = '已審核發布';
      case 'pending_review':
        bg = SeniorTheme.warningBg;
        fg = SeniorTheme.warningFg;
        label = '待審核';
      case 'needs_revision':
        bg = SeniorTheme.warningBg;
        fg = SeniorTheme.warningFg;
        label = '需修改';
      case 'rejected':
        bg = SeniorTheme.dangerBg;
        fg = SeniorTheme.dangerFg;
        label = '已退件';
      case 'draft':
        bg = SeniorTheme.fullBg;
        fg = SeniorTheme.fullFg;
        label = '草稿';
      default:
        bg = SeniorTheme.dangerBg;
        fg = SeniorTheme.dangerFg;
        label = '已取消';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          height: 1.2,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.label,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String label;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: backgroundColor ?? SeniorTheme.background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: SeniorTheme.border, width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          height: 1.2,
          fontWeight: FontWeight.w700,
          color: foregroundColor ?? SeniorTheme.ink,
        ),
      ),
    );
  }
}
