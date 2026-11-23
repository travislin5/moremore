import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/features/vendor_admin/course_form_dialog.dart';
import 'package:senior_course_app/features/vendor_admin/roster_dialog.dart';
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
  List<Course> _courses = [];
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
    final publishedCount = _courses.where((c) => c.isPublished).length;
    final totalEnrolled =
        _courses.fold<int>(0, (sum, c) => sum + c.enrolledCount);

    return Scaffold(
      appBar: AppBar(
        title: const Text('樂齡課程管理後台 (Vendor)'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: OutlinedButton.icon(
              onPressed: () => widget.auth.setSeniorPreviewOnWeb(true),
              icon: const Icon(Icons.phone_iphone_rounded),
              label: const Text('預覽長輩畫面'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: ElevatedButton.icon(
              onPressed: () => _openCreateOrEdit(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('新增課程'),
            ),
          ),
          IconButton(
            tooltip: '重新整理',
            onPressed: _loadCourses,
            icon: const Icon(Icons.refresh_rounded, size: 28),
          ),
          TextButton.icon(
            onPressed: () => widget.auth.logout(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('登出', style: TextStyle(fontSize: 17)),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _StatCard(
                  label: '總課程數',
                  value: '${_courses.length}',
                  icon: Icons.menu_book_rounded,
                ),
                _StatCard(
                  label: '開放報名中',
                  value: '$publishedCount',
                  icon: Icons.check_circle_outline_rounded,
                ),
                _StatCard(
                  label: '總報名人次',
                  value: '$totalEnrolled',
                  icon: Icons.groups_rounded,
                ),
              ],
            ),
            const SizedBox(height: 24),
            Expanded(child: _buildTableArea()),
          ],
        ),
      ),
    );
  }

  Widget _buildTableArea() {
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

    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            dataRowMinHeight: 64,
            dataRowMaxHeight: 84,
            headingTextStyle: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: SeniorTheme.ink,
            ),
            dataTextStyle: const TextStyle(
              fontSize: 16,
              color: SeniorTheme.ink,
            ),
            columns: const [
              DataColumn(label: Text('課程名稱')),
              DataColumn(label: Text('分類')),
              DataColumn(label: Text('講師')),
              DataColumn(label: Text('上課時間')),
              DataColumn(label: Text('報名人數 / 上限')),
              DataColumn(label: Text('狀態')),
              DataColumn(label: Text('操作')),
            ],
            rows: _courses.map((course) {
              return DataRow(
                cells: [
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 280),
                      child: Text(
                        course.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  DataCell(Text(course.category)),
                  DataCell(Text(course.instructorName)),
                  DataCell(Text(DateFormatters.shortDateTime(course.startTime))),
                  DataCell(
                    Text(
                      '${course.enrolledCount} / ${course.capacity}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  DataCell(_StatusPill(status: course.status)),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton.icon(
                          onPressed: () => _openRoster(course),
                          icon: const Icon(Icons.people_alt_outlined),
                          label: const Text('查看名單'),
                        ),
                        const SizedBox(width: 6),
                        TextButton.icon(
                          onPressed: () => _openCreateOrEdit(existing: course),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('編輯'),
                        ),
                        if (!course.isCancelled) ...[
                          const SizedBox(width: 6),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: SeniorTheme.dangerFg,
                            ),
                            onPressed: () => _confirmCancelCourse(course),
                            icon: const Icon(Icons.cancel_outlined),
                            label: const Text('取消課程'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Icon(icon, size: 38, color: SeniorTheme.primary),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      color: SeniorTheme.inkSecondary,
                    ),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: SeniorTheme.ink,
                    ),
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
        label = '已發布';
      case 'draft':
        bg = SeniorTheme.enrolledBg;
        fg = SeniorTheme.enrolledFg;
        label = '草稿';
      default:
        bg = SeniorTheme.dangerBg;
        fg = SeniorTheme.dangerFg;
        label = '已取消';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
