import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/features/senior_detail/senior_course_detail_screen.dart';
import 'package:senior_course_app/models/course.dart';

class SeniorCatalogScreen extends StatefulWidget {
  const SeniorCatalogScreen({
    required this.auth,
    required this.refreshSignal,
    required this.onEnrollmentChanged,
    this.onCourseCountChanged,
    super.key,
  });

  final AuthController auth;
  final int refreshSignal;
  final VoidCallback onEnrollmentChanged;
  final ValueChanged<int>? onCourseCountChanged;

  @override
  State<SeniorCatalogScreen> createState() => _SeniorCatalogScreenState();
}

class _SeniorCatalogScreenState extends State<SeniorCatalogScreen> {
  static const _categories = [
    ('全部', '全部'),
    ('數位科技', '數位'),
    ('運動保健', '運動'),
    ('藝文手作', '藝文'),
    ('生活保健', '保健'),
  ];

  String _selectedCategory = '全部';
  List<Course> _courses = [];
  bool _loading = true;
  String? _error;
  int _loadRequestId = 0;
  String? _loadedUserId;

  @override
  void initState() {
    super.initState();
    _loadedUserId = widget.auth.user?.id;
    widget.auth.addListener(_handleAuthChanged);
    _loadCourses();
  }

  @override
  void didUpdateWidget(covariant SeniorCatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth) {
      oldWidget.auth.removeListener(_handleAuthChanged);
      widget.auth.addListener(_handleAuthChanged);
    }
    if (_loadedUserId != widget.auth.user?.id) {
      _handleAuthChanged();
      return;
    }
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadCourses();
    }
  }

  @override
  void dispose() {
    widget.auth.removeListener(_handleAuthChanged);
    super.dispose();
  }

  void _handleAuthChanged() {
    final nextUserId = widget.auth.user?.id;
    if (nextUserId == _loadedUserId) return;
    _loadedUserId = nextUserId;
    // Invalidate any in-flight catalog request from the previous account and
    // immediately clear cached enrollment badges before fetching for the new user.
    _loadRequestId++;
    if (!mounted) return;
    setState(() {
      _courses = [];
      _error = null;
      _loading = true;
    });
    _loadCourses();
  }

  Future<void> _loadCourses() async {
    final requestId = ++_loadRequestId;
    final requestUserId = widget.auth.user?.id;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list =
          await widget.auth.api.fetchCourses(category: _selectedCategory);
      if (!mounted ||
          requestId != _loadRequestId ||
          widget.auth.user?.id != requestUserId) {
        return;
      }
      setState(() => _courses = list);
      if (_selectedCategory == '全部') {
        widget.onCourseCountChanged?.call(list.length);
      }
    } catch (e) {
      if (!mounted ||
          requestId != _loadRequestId ||
          widget.auth.user?.id != requestUserId) {
        return;
      }
      setState(() => _error = e.toString());
    } finally {
      if (mounted &&
          requestId == _loadRequestId &&
          widget.auth.user?.id == requestUserId) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _openDetail(Course course) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SeniorCourseDetailScreen(
          auth: widget.auth,
          courseId: course.id,
          initialCourse: course,
        ),
      ),
    );
    if (changed == true) {
      widget.onEnrollmentChanged();
      await _loadCourses();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Spacious, clean category pills with generous breathing room
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _categories.map((entry) {
                  final (dbValue, shortLabel) = entry;
                  final selected = dbValue == _selectedCategory;
                  final (catBg, catFg, catSolid, catIcon) =
                      SeniorTheme.categoryStyle(dbValue);
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Material(
                      color: selected ? catSolid : catBg,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          setState(() => _selectedCategory = dbValue);
                          _loadCourses();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: selected ? catSolid : catFg.withOpacity(0.28),
                              width: 1.4,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                catIcon,
                                size: 19,
                                color: selected ? Colors.white : catFg,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                shortLabel,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: selected ? Colors.white : catFg,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading && _courses.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 56,
                color: SeniorTheme.dangerFg,
              ),
              const SizedBox(height: 12),
              Text(
                '連線失敗，請再試一次',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _loadCourses,
                  icon: const Icon(Icons.refresh_rounded, size: 26),
                  label: const Text('重新載入'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_courses.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadCourses,
        child: ListView(
          padding: const EdgeInsets.all(32),
          children: const [
            SizedBox(height: 60),
            Icon(Icons.event_available_rounded,
                size: 64, color: SeniorTheme.inkSecondary),
            SizedBox(height: 16),
            Text(
              '目前沒有課程',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCourses,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        itemCount: _courses.length,
        separatorBuilder: (_, __) => const SizedBox(height: 22),
        itemBuilder: (context, index) {
          final course = _courses[index];
          return RepaintBoundary(
            child: _MagazineCourseCard(
              course: course,
              onTap: () => _openDetail(course),
            ),
          );
        },
      ),
    );
  }
}

/// Clean, calm editorial course card (Design A):
/// - Sleek cover photo with Category (top-left) and Price (top-right)
/// - Title + concise 2-line Time & Location
/// - Single uncluttered footer with one seat status + clear CTA button
class _MagazineCourseCard extends StatelessWidget {
  const _MagazineCourseCard({
    required this.course,
    required this.onTap,
  });

  final Course course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (catBg, catFg, _, catIcon) =
        SeniorTheme.categoryStyle(course.category);

    final (statusIcon, statusText, statusColor, ctaText) = course.isEnrolled
        ? (
            Icons.check_circle_rounded,
            '您已報名',
            SeniorTheme.enrolledFg,
            '查看詳情',
          )
        : course.isFull
            ? (
                Icons.block_rounded,
                '名額已滿',
                SeniorTheme.fullFg,
                '查看介紹',
              )
            : course.remainingSeats <= 3
                ? (
                    Icons.local_fire_department_rounded,
                    '僅剩 ${course.remainingSeats} 名',
                    SeniorTheme.warningFg,
                    '看詳情・報名',
                  )
                : (
                    Icons.event_seat_rounded,
                    '尚餘 ${course.remainingSeats} 名',
                    SeniorTheme.primaryDark,
                    '看詳情・報名',
                  );

    final scheduleText = course.isRecurring
        ? '${DateFormatters.primaryCourseSchedule(course)}（共 ${course.totalSessions} 堂）'
        : DateFormatters.primaryCourseSchedule(course);

    return Card(
      color: SeniorTheme.surface,
      clipBehavior: Clip.antiAlias,
      elevation: course.isEnrolled ? 2 : 0,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: course.isEnrolled
              ? SeniorTheme.enrolledAccent
              : SeniorTheme.border,
          width: course.isEnrolled ? 3 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (course.isEnrolled)
              Container(
                color: SeniorTheme.enrolledBg,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: const Row(
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 20,
                      color: SeniorTheme.enrolledAccent,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '您已報名這堂課',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: SeniorTheme.enrolledFg,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            // Cover photo: Category pill (top-left) + Price pill (top-right)
            Stack(
              children: [
                _CoverVisual(
                  imageUrl: course.coverImageUrl,
                  category: course.category,
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: catBg.withValues(alpha: 0.94),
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
                        Icon(catIcon, size: 14, color: catFg),
                        const SizedBox(width: 4),
                        Text(
                          course.category,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: catFg,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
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
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Unmistakable Hero Course Title
                  Text(
                    course.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF111827),
                      height: 1.28,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 2. Calm, quiet supporting metadata (never competes with title)
                  _ConciseInfoRow(
                    icon: Icons.calendar_today_rounded,
                    text: scheduleText,
                  ),
                  const SizedBox(height: 5),
                  _ConciseInfoRow(
                    icon: course.isOnline
                        ? Icons.videocam_outlined
                        : Icons.place_outlined,
                    text: course.isOnline
                        ? '線上視訊上課'
                        : '實體・${course.locationOrLink}',
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: SeniorTheme.border),
                  const SizedBox(height: 12),
                  // 3. Quiet seat status + clean CTA button
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(statusIcon, size: 18, color: statusColor),
                            const SizedBox(width: 5),
                            Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ],
                        ),
                        if (course.isEnrolled || course.isFull)
                          OutlinedButton(
                            onPressed: onTap,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(112, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 9,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                              foregroundColor: SeniorTheme.inkSecondary,
                              side: const BorderSide(
                                color: SeniorTheme.cardBorder,
                                width: 1.2,
                              ),
                            ),
                            child: Text(ctaText),
                          )
                        else
                          ElevatedButton(
                            onPressed: onTap,
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(124, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 9,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: Text(ctaText),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverVisual extends StatelessWidget {
  const _CoverVisual({
    required this.imageUrl,
    required this.category,
  });

  final String? imageUrl;
  final String category;

  Widget _fallback() {
    return Container(
      height: 156,
      width: double.infinity,
      color: SeniorTheme.primarySoft,
      alignment: Alignment.center,
      child: const Icon(
        Icons.menu_book_rounded,
        size: 48,
        color: SeniorTheme.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) {
      return _fallback();
    }

    return SizedBox(
      height: 156,
      width: double.infinity,
      child: Image.network(
        imageUrl!,
        fit: BoxFit.cover,
        cacheHeight: 340,
        errorBuilder: (_, __, ___) => _fallback(),
      ),
    );
  }
}

class _ConciseInfoRow extends StatelessWidget {
  const _ConciseInfoRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 20, color: const Color(0xFF8B95A5)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: SeniorTheme.inkSecondary,
              height: 1.38,
            ),
          ),
        ),
      ],
    );
  }
}
