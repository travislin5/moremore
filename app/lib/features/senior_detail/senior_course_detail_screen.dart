import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/features/auth/complete_profile_screen.dart';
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
  int _refreshRequestId = 0;

  @override
  void initState() {
    super.initState();
    _course = widget.initialCourse;
    _refresh();
  }

  Future<void> _refresh() async {
    final requestId = ++_refreshRequestId;
    final requestUserId = widget.auth.user?.id;
    setState(() {
      _loading = _course == null;
      _error = null;
    });
    try {
      final latest = await widget.auth.api.fetchCourseDetail(widget.courseId);
      if (!mounted ||
          requestId != _refreshRequestId ||
          widget.auth.user?.id != requestUserId) {
        return;
      }
      setState(() => _course = latest);
    } catch (e) {
      if (!mounted ||
          requestId != _refreshRequestId ||
          widget.auth.user?.id != requestUserId) {
        return;
      }
      setState(() => _error = e.toString());
    } finally {
      if (mounted &&
          requestId == _refreshRequestId &&
          widget.auth.user?.id == requestUserId) {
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
            promptMessage: '請先登入，完成後立即報名',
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

    // Ensure Google-signed-in learners have a verified contact phone before enrolling.
    if (widget.auth.user?.needsProfileCompletion ?? false) {
      final completed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => CompleteProfileScreen(auth: widget.auth),
        ),
      );
      if (completed != true || !mounted) return;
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
          contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.check_circle_rounded,
                size: 80,
                color: SeniorTheme.primary,
              ),
              const SizedBox(height: 16),
              const Text(
                '報名成功！請準時出席',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  color: SeniorTheme.ink,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                updated.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: SeniorTheme.inkSecondary,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('知道了'),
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

  /// Protected cancellation with full-width stacked buttons (zero mis-taps at large font).
  Future<void> _handleUnenroll() async {
    final course = _course;
    if (course == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '確定取消報名？',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: SeniorTheme.ink,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '取消後，名額會讓給其他學員。',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodyLarge,
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('保留課程'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: SeniorTheme.dangerFg,
                side: const BorderSide(
                  color: SeniorTheme.dangerFg,
                  width: 2,
                ),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('確定取消'),
            ),
          ],
        ),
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
          content: Text('已取消報名', style: TextStyle(fontSize: 18)),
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
                        _error ?? '找不到課程',
                        style: textTheme.bodyLarge,
                      ),
                    ),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
                        children: [
                          if (course.coverImageUrl != null &&
                              course.coverImageUrl!.isNotEmpty) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: SizedBox(
                                height: 190,
                                child: Image.network(
                                  course.coverImageUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          _DetailStatusBand(course: course),
                          const SizedBox(height: 14),
                          Text(course.title, style: textTheme.headlineMedium),
                          const SizedBox(height: 16),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _DetailRow(
                                    icon: Icons.schedule_rounded,
                                    label: course.isRecurring ? '上課時段（期課）' : '時間',
                                    value: course.isRecurring
                                        ? '${DateFormatters.primaryCourseSchedule(course)}\n${DateFormatters.recurringRangeLine(course) ?? ""}'
                                        : DateFormatters.courseSchedule(
                                            course.startTime,
                                            course.endTime,
                                          ),
                                  ),
                                  const Divider(height: 24),
                                  _DetailRow(
                                    icon: course.isOnline
                                        ? Icons.videocam_rounded
                                        : Icons.location_on_rounded,
                                    label: course.isOnline ? '線上連結' : '地點',
                                    value: course.locationOrLink,
                                  ),
                                  const Divider(height: 24),
                                  _DetailRow(
                                    icon: Icons.person_rounded,
                                    label: '講師',
                                    value: course.instructorName,
                                  ),
                                  const Divider(height: 24),
                                  _DetailRow(
                                    icon: Icons.groups_rounded,
                                    label: '名額',
                                    value:
                                        '剩 ${course.remainingSeats} 名（共 ${course.capacity} 名）',
                                  ),
                                  const Divider(height: 24),
                                  _DetailRow(
                                    icon: Icons.payments_outlined,
                                    label: '費用',
                                    value: course.isFree
                                        ? '免費參加'
                                        : '${course.priceLabel}（現場繳費）',
                                    valueColor: course.isFree
                                        ? SeniorTheme.availableFg
                                        : SeniorTheme.primaryDark,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          if (course.isRecurring &&
                              course.sessions.isNotEmpty) ...[
                            Builder(
                              builder: (context) {
                                final skippedCount = course.sessions
                                    .where((s) => s.isCancelled)
                                    .length;
                                final activeCount =
                                    course.sessions.length - skippedCount;
                                return Text(
                                  skippedCount > 0
                                      ? '上課日期一覽（共 $activeCount 堂・$skippedCount 天停課）'
                                      : '上課日期一覽（共 $activeCount 堂）',
                                  style: textTheme.headlineSmall,
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  children: course.sessions.map((s) {
                                    final cancelled = s.isCancelled;
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 7,
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: cancelled
                                                  ? SeniorTheme.dangerBg
                                                  : SeniorTheme.primarySoft,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              cancelled
                                                  ? '停課'
                                                  : '第 ${s.sessionNumber} 堂',
                                              style: TextStyle(
                                                fontSize: 16,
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
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w600,
                                                    color: cancelled
                                                        ? SeniorTheme
                                                            .inkSecondary
                                                        : SeniorTheme.ink,
                                                    decoration: cancelled
                                                        ? TextDecoration
                                                            .lineThrough
                                                        : null,
                                                  ),
                                                ),
                                                if (cancelled) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    (s.note != null &&
                                                            s.note!.isNotEmpty)
                                                        ? '當日停課（${s.note}）'
                                                        : '當日停課（不需出席）',
                                                    style: const TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          SeniorTheme.dangerFg,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                          Text('課程介紹', style: textTheme.headlineSmall),
                          const SizedBox(height: 10),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Text(
                                course.description,
                                style: textTheme.bodyLarge,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
        bottomNavigationBar: course == null
            ? null
            : SafeArea(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: SeniorTheme.surface,
                    border: Border(
                      top: BorderSide(color: SeniorTheme.cardBorder, width: 1.4),
                    ),
                  ),
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: _buildActionButton(course),
                    ),
                  ),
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
            side: const BorderSide(color: SeniorTheme.dangerFg, width: 2),
            minimumSize: const Size(double.infinity, 62),
          ),
          icon: const Icon(Icons.cancel_outlined, size: 28),
          label: Text(_submitting ? '處理中...' : '取消報名'),
        ),
      );
    }

    if (course.isFull) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: null,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 62),
          ),
          child: const Text('本課程已額滿'),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _submitting ? null : _handleEnroll,
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 64),
        ),
        icon: const Icon(Icons.how_to_reg_rounded, size: 28),
        label: Text(
          _submitting
              ? '報名中...'
              : (course.isFree ? '一鍵免費報名' : '一鍵報名（${course.priceLabel}）'),
        ),
      ),
    );
  }
}

class _DetailStatusBand extends StatelessWidget {
  const _DetailStatusBand({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon, text) = course.isCancelled
        ? (
            SeniorTheme.dangerBg,
            SeniorTheme.dangerFg,
            Icons.warning_amber_rounded,
            '此課程已取消',
          )
        : course.isEnrolled
            ? (
                SeniorTheme.enrolledBg,
                SeniorTheme.enrolledFg,
                Icons.check_circle_rounded,
                '您已報名這堂課',
              )
            : course.isFull
                ? (
                    SeniorTheme.fullBg,
                    SeniorTheme.fullFg,
                    Icons.block_rounded,
                    '目前已額滿',
                  )
                : (
                    SeniorTheme.availableBg,
                    SeniorTheme.availableFg,
                    Icons.event_seat_rounded,
                    '開放報名・剩 ${course.remainingSeats} 名',
                  );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withOpacity(0.4), width: 1.4),
      ),
      child: Row(
        children: [
          Icon(icon, size: 26, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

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
                  fontWeight: FontWeight.w800,
                  color: SeniorTheme.inkSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? SeniorTheme.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
