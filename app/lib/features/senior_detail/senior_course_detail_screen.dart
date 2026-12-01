import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/core/utils/share_helper.dart';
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

  void _handleBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(_didMutate);
    } else {
      widget.auth.markInitialAdminRedirectDone();
      Navigator.of(context).pushReplacementNamed('/');
    }
  }

  Future<void> _openShareSheet(Course course) async {
    final directUrl = ShareHelper.courseDirectUrl(course.id);
    final inviteText = ShareHelper.buildInviteText(course);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SeniorTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: SeniorTheme.cardBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '分享這堂課程給親友',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: SeniorTheme.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '關閉',
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 26,
                        color: SeniorTheme.inkSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: SeniorTheme.background,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: SeniorTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        course.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: SeniorTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        directUrl,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: SeniorTheme.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 56,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF06C755),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () async {
                      final opened = ShareHelper.openLineShare(course);
                      if (!opened) {
                        await Clipboard.setData(
                          ClipboardData(text: inviteText),
                        );
                      }
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            opened
                                ? '已開啟 LINE 分享視窗！'
                                : '已複製邀請文字，請貼到 LINE 分享給親友！',
                            style: const TextStyle(fontSize: 16),
                          ),
                          backgroundColor: const Color(0xFF06C755),
                        ),
                      );
                    },
                    icon: const Icon(Icons.chat_bubble_rounded, size: 22),
                    label: const Text(
                      '分享到 LINE',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 54,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: directUrl));
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            '已複製課程連結，可以直接貼給親友囉！',
                            style: TextStyle(fontSize: 16),
                          ),
                          backgroundColor: SeniorTheme.primary,
                        ),
                      );
                    },
                    icon: const Icon(Icons.link_rounded, size: 22),
                    label: const Text(
                      '複製課程連結',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 50,
                  child: TextButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: inviteText));
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            '已複製完整課程邀請文字！',
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_all_rounded, size: 20),
                    label: const Text(
                      '複製完整邀請文字（含時間與地點）',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final course = _course;
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('課程詳情'),
          leading: IconButton(
            tooltip: '返回',
            icon: const Icon(Icons.arrow_back_rounded, size: 30),
            onPressed: _handleBack,
          ),
          actions: [
            if (course != null)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextButton.icon(
                  onPressed: () => _openShareSheet(course),
                  style: TextButton.styleFrom(
                    foregroundColor: SeniorTheme.primary,
                    backgroundColor: SeniorTheme.primarySoft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: const Icon(Icons.share_rounded, size: 20),
                  label: const Text(
                    '分享',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : course == null
                ? Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Icon(
                              Icons.search_off_rounded,
                              size: 64,
                              color: SeniorTheme.inkSecondary,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _error ?? '找不到這堂課程（可能已下架或連結有誤）',
                              textAlign: TextAlign.center,
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 22),
                            ElevatedButton.icon(
                              onPressed: () {
                                widget.auth.markInitialAdminRedirectDone();
                                Navigator.of(context).pushReplacementNamed('/');
                              },
                              icon: const Icon(Icons.home_rounded, size: 24),
                              label: const Text('回到課程首頁'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 880;
                      if (isWide) {
                        return _buildDesktopLayout(course, textTheme);
                      }
                      return _buildMobileLayout(course, textTheme);
                    },
                  ),
        bottomNavigationBar: course == null
            ? null
            : Builder(
                builder: (context) {
                  final isWide = MediaQuery.sizeOf(context).width >= 880;
                  if (isWide) return const SizedBox.shrink();
                  return _buildMobileBottomBar(course);
                },
              ),
      ),
    );
  }

  /// Mobile-first editorial layout optimized for phones & large senior fonts.
  Widget _buildMobileLayout(Course course, TextTheme textTheme) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 36),
        children: [
          _HeroCover(course: course, height: 235, fullBleed: true),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (course.isEnrolled ||
                        course.isCancelled ||
                        course.isFull) ...[
                      _DetailStatusBand(course: course),
                      const SizedBox(height: 14),
                    ],
                    Text(
                      course.title,
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                        height: 1.35,
                        letterSpacing: 0.25,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _InstructorCard(instructorName: course.instructorName),
                    const SizedBox(height: 16),
                    _SeatProgressCard(course: course),
                    const SizedBox(height: 16),
                    _InfoHighlightsCard(course: course),
                    const SizedBox(height: 22),
                    _SectionTitle(
                      icon: Icons.auto_stories_rounded,
                      title: '關於這堂課',
                    ),
                    const SizedBox(height: 10),
                    _DescriptionCard(description: course.description),
                    if (course.isRecurring && course.sessions.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      _RecurringSessionsSection(course: course),
                    ],
                    const SizedBox(height: 20),
                    _ReassuranceCard(isFree: course.isFree),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Desktop 2-column layout (Main editorial story left + Sticky booking card right).
  Widget _buildDesktopLayout(Course course, TextTheme textTheme) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 7,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _HeroCover(course: course, height: 320, fullBleed: false),
                      const SizedBox(height: 22),
                      Text(
                        course.title,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF111827),
                          height: 1.32,
                          letterSpacing: 0.25,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _InstructorCard(instructorName: course.instructorName),
                      const SizedBox(height: 24),
                      _SectionTitle(
                        icon: Icons.auto_stories_rounded,
                        title: '關於這堂課',
                      ),
                      const SizedBox(height: 12),
                      _DescriptionCard(description: course.description),
                      if (course.isRecurring && course.sessions.isNotEmpty) ...[
                        const SizedBox(height: 26),
                        _RecurringSessionsSection(course: course),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 28),
                Expanded(
                  flex: 4,
                  child: Card(
                    elevation: 1,
                    shadowColor: Colors.black12,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: const BorderSide(
                        color: SeniorTheme.cardBorder,
                        width: 1.2,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                course.isFree ? '免費參加' : course.priceLabel,
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  color: course.isFree
                                      ? const Color(0xFF2E7D5B)
                                      : SeniorTheme.ink,
                                ),
                              ),
                              if (!course.isFree) ...[
                                const SizedBox(width: 8),
                                const Text(
                                  '現場繳費',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: SeniorTheme.inkSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 14),
                          _DetailStatusBand(course: course),
                          const SizedBox(height: 14),
                          _SeatProgressCard(course: course, embedded: true),
                          const SizedBox(height: 16),
                          _InfoHighlightsCard(course: course, embedded: true),
                          const SizedBox(height: 18),
                          _buildActionButton(course),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: () => _openShareSheet(course),
                              icon: const Icon(Icons.share_rounded, size: 20),
                              label: const Text(
                                '分享給親友（LINE）',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _ReassuranceCard(isFree: course.isFree, compact: true),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileBottomBar(Course course) {
    final seatCaption = course.isCancelled
        ? '課程已取消'
        : course.isEnrolled
            ? '您已報名成功'
            : course.isFull
                ? '目前已額滿'
                : (course.remainingSeats <= 3
                    ? '僅剩 ${course.remainingSeats} 名'
                    : '尚餘 ${course.remainingSeats} 名');

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: const BoxDecoration(
          color: SeniorTheme.surface,
          border: Border(
            top: BorderSide(color: SeniorTheme.border, width: 1.2),
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 12,
              offset: Offset(0, -3),
            ),
          ],
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Row(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (course.isFree)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE7F5EE),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '免費參加',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E6B4B),
                            letterSpacing: 0.2,
                          ),
                        ),
                      )
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          const Text(
                            'NT\$',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: SeniorTheme.inkSecondary,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${course.priceTwd}',
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              color: SeniorTheme.ink,
                              height: 1.15,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 2),
                    Text(
                      seatCaption,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: course.isEnrolled
                            ? SeniorTheme.enrolledFg
                            : (course.remainingSeats <= 3 && !course.isFull
                                ? SeniorTheme.warningFg
                                : SeniorTheme.inkSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(child: _buildActionButton(course, compactLabel: true)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(Course course, {bool compactLabel = false}) {
    if (course.isCancelled) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: null,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 56),
          ),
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
            minimumSize: const Size(double.infinity, 56),
          ),
          icon: const Icon(Icons.cancel_outlined, size: 24),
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
            minimumSize: const Size(double.infinity, 56),
          ),
          child: const Text('本課程已額滿'),
        ),
      );
    }

    final ctaText = _submitting
        ? '報名中...'
        : (compactLabel
            ? (course.isFree ? '免費報名' : '立即報名')
            : (course.isFree ? '一鍵免費報名' : '一鍵報名（${course.priceLabel}）'));

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _submitting ? null : _handleEnroll,
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 56),
        ),
        icon: const Icon(Icons.how_to_reg_rounded, size: 24),
        label: Text(ctaText),
      ),
    );
  }
}

class _HeroCover extends StatelessWidget {
  const _HeroCover({
    required this.course,
    required this.height,
    required this.fullBleed,
  });

  final Course course;
  final double height;
  final bool fullBleed;

  @override
  Widget build(BuildContext context) {
    final (catBg, catFg, _, catIcon) =
        SeniorTheme.categoryStyle(course.category);
    final hasImage =
        course.coverImageUrl != null && course.coverImageUrl!.isNotEmpty;

    final content = SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasImage)
            Image.network(
              course.coverImageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _fallbackVisual(catBg, catFg, catIcon),
            )
          else
            _fallbackVisual(catBg, catFg, catIcon),
          // Subtle bottom gradient for polish
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x18000000),
                  Colors.transparent,
                  Color(0x38000000),
                ],
                stops: [0.0, 0.55, 1.0],
              ),
            ),
          ),
          Positioned(
            top: 14,
            left: 16,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: catBg.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(catIcon, size: 15, color: catFg),
                      const SizedBox(width: 4),
                      Text(
                        course.category,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: catFg,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
                if (course.isFeatured) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 15,
                          color: Color(0xFFB45309),
                        ),
                        SizedBox(width: 3),
                        Text(
                          '精選',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF92400E),
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Positioned(
            top: 14,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: course.isFree
                    ? const Color(0xFF2E7D5B)
                    : const Color(0xFF4B5563),
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: Text(
                course.priceLabel,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1.15,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (fullBleed) {
      return ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
        child: content,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: content,
    );
  }

  Widget _fallbackVisual(Color bg, Color fg, IconData icon) {
    return Container(
      color: bg,
      alignment: Alignment.center,
      child: Icon(icon, size: 64, color: fg.withValues(alpha: 0.55)),
    );
  }
}

class _InstructorCard extends StatelessWidget {
  const _InstructorCard({required this.instructorName});

  final String instructorName;

  @override
  Widget build(BuildContext context) {
    final trimmed = instructorName.trim();
    final initial = trimmed.isNotEmpty ? trimmed.characters.first : '師';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: SeniorTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SeniorTheme.border, width: 1.1),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: SeniorTheme.primarySoft,
            child: Text(
              initial,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: SeniorTheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '授課講師',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: SeniorTheme.inkSecondary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  instructorName,
                  style: const TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w800,
                    color: SeniorTheme.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SeatProgressCard extends StatelessWidget {
  const _SeatProgressCard({
    required this.course,
    this.embedded = false,
  });

  final Course course;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final fillRatio = course.capacity > 0
        ? (course.enrolledCount / course.capacity).clamp(0.0, 1.0)
        : 0.0;
    final isScarcity = !course.isFull && course.remainingSeats <= 3;

    final barColor = course.isFull
        ? SeniorTheme.fullFg
        : (isScarcity ? SeniorTheme.warningFg : SeniorTheme.primary);
    final rightText = course.isFull
        ? '名額已滿'
        : (isScarcity
            ? '僅剩 ${course.remainingSeats} 名'
            : '尚餘 ${course.remainingSeats} 名');

    final inner = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isScarcity
                  ? Icons.local_fire_department_rounded
                  : Icons.groups_rounded,
              size: 20,
              color: barColor,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '已報名 ${course.enrolledCount} / ${course.capacity} 人',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: SeniorTheme.ink,
                ),
              ),
            ),
            Text(
              rightText,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: barColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: fillRatio,
            minHeight: 9,
            backgroundColor: SeniorTheme.border,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );

    if (embedded) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: SeniorTheme.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SeniorTheme.border),
        ),
        child: inner,
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SeniorTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SeniorTheme.border, width: 1.1),
      ),
      child: inner,
    );
  }
}

class _InfoHighlightsCard extends StatelessWidget {
  const _InfoHighlightsCard({
    required this.course,
    this.embedded = false,
  });

  final Course course;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final scheduleValue = course.isRecurring
        ? '${DateFormatters.primaryCourseSchedule(course)}\n${DateFormatters.recurringRangeLine(course) ?? ""}'
        : DateFormatters.courseSchedule(course.startTime, course.endTime);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DetailRow(
          icon: Icons.calendar_today_rounded,
          label: course.isRecurring ? '上課時間（期課）' : '上課時間',
          value: scheduleValue,
        ),
        const Divider(height: 22, color: SeniorTheme.border),
        _DetailRow(
          icon: course.isOnline
              ? Icons.videocam_rounded
              : Icons.location_on_rounded,
          label: course.isOnline ? '線上視訊上課' : '上課地點',
          value: course.locationOrLink,
        ),
        if (!embedded) ...[
          const Divider(height: 22, color: SeniorTheme.border),
          _DetailRow(
            icon: Icons.payments_outlined,
            label: '課程費用',
            value: course.isFree
                ? '免費參加'
                : '${course.priceLabel}（現場繳費，免線上刷卡）',
            valueColor: course.isFree
                ? const Color(0xFF2E7D5B)
                : SeniorTheme.ink,
          ),
        ],
      ],
    );

    if (embedded) {
      return content;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: SeniorTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SeniorTheme.border, width: 1.1),
      ),
      child: content,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.title,
  });

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 22, color: SeniorTheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w900,
              color: SeniorTheme.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _DescriptionCard extends StatelessWidget {
  const _DescriptionCard({required this.description});

  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: SeniorTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SeniorTheme.border, width: 1.1),
      ),
      child: Text(
        description,
        style: const TextStyle(
          fontSize: 18.5,
          height: 1.65,
          fontWeight: FontWeight.w500,
          color: SeniorTheme.ink,
        ),
      ),
    );
  }
}

class _RecurringSessionsSection extends StatelessWidget {
  const _RecurringSessionsSection({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final skippedCount = course.sessions.where((s) => s.isCancelled).length;
    final activeCount = course.sessions.length - skippedCount;
    final heading = skippedCount > 0
        ? '上課日期一覽（共 $activeCount 堂・$skippedCount 天停課）'
        : '上課日期一覽（共 $activeCount 堂）';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(icon: Icons.date_range_rounded, title: heading),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: SeniorTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: SeniorTheme.border, width: 1.1),
          ),
          child: Column(
            children: [
              for (var i = 0; i < course.sessions.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, color: SeniorTheme.border),
                _buildSessionRow(course.sessions[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSessionRow(CourseSession s) {
    final cancelled = s.isCancelled;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 72,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: cancelled
                  ? SeniorTheme.dangerBg
                  : SeniorTheme.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              cancelled ? '停課' : '第 ${s.sessionNumber} 堂',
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormatters.seniorCompactSchedule(s.startTime, s.endTime),
                  style: TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                    color: cancelled
                        ? SeniorTheme.inkSecondary
                        : SeniorTheme.ink,
                    decoration: cancelled ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (cancelled) ...[
                  const SizedBox(height: 3),
                  Text(
                    (s.note != null && s.note!.isNotEmpty)
                        ? '當日停課（${s.note}）'
                        : '當日停課（不需出席）',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: SeniorTheme.dangerFg,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReassuranceCard extends StatelessWidget {
  const _ReassuranceCard({
    required this.isFree,
    this.compact = false,
  });

  final bool isFree;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final points = [
      if (isFree) '全程免費參加，無需任何費用' else '免綁定信用卡，上課現場安心繳費',
      '開課前隨時可在「我的課」一鍵取消',
      '報名後自動保存在「我的課」，不怕忘記時間',
    ];

    return Container(
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: BoxDecoration(
        color: SeniorTheme.primarySoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!compact) ...[
            const Text(
              '安心報名說明',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: SeniorTheme.primaryDark,
              ),
            ),
            const SizedBox(height: 8),
          ],
          ...points.map(
            (text) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 18,
                      color: Color(0xFF2E7D5B),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: compact ? 14.5 : 16,
                        fontWeight: FontWeight.w600,
                        color: SeniorTheme.ink,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withValues(alpha: 0.35), width: 1.3),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: fg),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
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
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: SeniorTheme.primarySoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 22, color: SeniorTheme.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: SeniorTheme.inkSecondary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w700,
                  height: 1.38,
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
