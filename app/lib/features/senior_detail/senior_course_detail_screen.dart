import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/features/auth/login_screen.dart';
import 'package:senior_course_app/models/course.dart';

class SeniorCourseDetailScreen extends StatefulWidget {
  const SeniorCourseDetailScreen({
    required this.auth,
    required this.courseId,
    this.initialCourse,
    super.key,
  });

  final AuthController auth;
  final String courseId;
  final Course? initialCourse;

  @override
  State<SeniorCourseDetailScreen> createState() =>
      _SeniorCourseDetailScreenState();
}

class _SeniorCourseDetailScreenState extends State<SeniorCourseDetailScreen> {
  Course? _course;
  bool _loading = false;
  bool _submitting = false;
  bool _didMutate = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _course = widget.initialCourse;
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = _course == null;
      _error = null;
    });
    try {
      final latest = await widget.auth.api.fetchCourseDetail(widget.courseId);
      if (mounted) {
        setState(() => _course = latest);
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

  /// 1-Tap Enrollment -> prompts login if guest, then instant checkmark modal.
  Future<void> _handleEnroll() async {
    if (!widget.auth.isAuthenticated) {
      final loggedIn = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => LoginScreen(
            auth: widget.auth,
            isModal: true,
            promptMessage: '請先登入帳號，登入後將立即為您完成報名！',
          ),
        ),
      );
      if (loggedIn != true || !mounted) return;
      _didMutate = true;
      await _refresh();
      if (_course?.isEnrolled == true) {
        return;
      }
    }

    setState(() => _submitting = true);
    try {
      final updated = await widget.auth.api.enroll(widget.courseId);
      _didMutate = true;
      if (!mounted) return;
      setState(() => _course = updated);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle_rounded,
                size: 84,
                color: SeniorTheme.primary,
              ),
              const SizedBox(height: 16),
              const Text(
                '報名成功！請準時出席',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: SeniorTheme.ink,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '您已成功報名「${updated.title}」，之後可在「我的課程」查看上課時間。',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 19, height: 1.5),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('太好了，我知道了'),
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString(), style: const TextStyle(fontSize: 18)),
            backgroundColor: SeniorTheme.dangerFg,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  /// Protected cancellation with a clear confirmation dialog.
  Future<void> _handleUnenroll() async {
    final course = _course;
    if (course == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '確定要取消報名嗎？',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        content: Text(
          '取消「${course.title}」後，名額會釋出給其他長輩學員喔。',
          style: const TextStyle(fontSize: 19, height: 1.5),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('先不要'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: SeniorTheme.dangerFg,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('確定取消報名'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _submitting = true);
    try {
      final updated = await widget.auth.api.unenroll(widget.courseId);
      _didMutate = true;
      if (!mounted) return;
      setState(() => _course = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已為您取消報名。', style: TextStyle(fontSize: 18)),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString(), style: const TextStyle(fontSize: 18)),
            backgroundColor: SeniorTheme.dangerFg,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final course = _course;
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_didMutate);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('課程詳情'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, size: 30),
            onPressed: () => Navigator.of(context).pop(_didMutate),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : course == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _error ?? '找不到課程資料',
                        style: textTheme.bodyLarge,
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                    children: [
                      if (course.coverImageUrl != null &&
                          course.coverImageUrl!.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: SizedBox(
                            height: 210,
                            child: Image.network(
                              course.coverImageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          Chip(
                            label: Text(
                              course.category,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Chip(
                            label: Text(
                              '名額：${course.enrolledCount} / ${course.capacity} 人',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(course.title, style: textTheme.headlineMedium),
                      const SizedBox(height: 18),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _DetailRow(
                                icon: Icons.person_rounded,
                                label: '授課講師',
                                value: course.instructorName,
                              ),
                              const Divider(height: 24),
                              _DetailRow(
                                icon: Icons.schedule_rounded,
                                label: '上課時間',
                                value: DateFormatters.courseSchedule(
                                  course.startTime,
                                  course.endTime,
                                ),
                              ),
                              const Divider(height: 24),
                              _DetailRow(
                                icon: course.isOnline
                                    ? Icons.videocam_rounded
                                    : Icons.location_on_rounded,
                                label: course.isOnline ? '線上會議室' : '上課地點',
                                value: course.locationOrLink,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text('課程內容介紹', style: textTheme.headlineSmall),
                      const SizedBox(height: 10),
                      Text(course.description, style: textTheme.bodyLarge),
                    ],
                  ),
        bottomNavigationBar: course == null
            ? null
            : SafeArea(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: SeniorTheme.surface,
                    border: Border(
                      top: BorderSide(color: SeniorTheme.border, width: 1.2),
                    ),
                  ),
                  child: _buildActionButton(course),
                ),
              ),
      ),
    );
  }

  Widget _buildActionButton(Course course) {
    if (course.isCancelled) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: null,
          child: const Text('此課程已取消'),
        ),
      );
    }

    if (course.isEnrolled) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _submitting ? null : _handleUnenroll,
          style: OutlinedButton.styleFrom(
            foregroundColor: SeniorTheme.dangerFg,
            side: const BorderSide(color: SeniorTheme.dangerFg, width: 1.8),
            minimumSize: const Size(double.infinity, 60),
          ),
          icon: const Icon(Icons.cancel_outlined, size: 28),
          label: Text(_submitting ? '處理中...' : '您已報名（點此取消報名）'),
        ),
      );
    }

    if (course.isFull) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: null,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 60),
          ),
          child: const Text('很抱歉，本課程已額滿'),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _submitting ? null : _handleEnroll,
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 62),
        ),
        icon: const Icon(Icons.how_to_reg_rounded, size: 28),
        label: Text(
          _submitting ? '正在為您報名...' : '立即一鍵報名（尚餘 ${course.remainingSeats} 名額）',
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 28, color: SeniorTheme.primary),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: SeniorTheme.inkSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: SeniorTheme.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
