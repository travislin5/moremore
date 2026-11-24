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

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  @override
  void didUpdateWidget(covariant SeniorCatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadCourses();
    }
  }

  Future<void> _loadCourses() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list =
          await widget.auth.api.fetchCourses(category: _selectedCategory);
      if (mounted) {
        setState(() => _courses = list);
        if (_selectedCategory == '全部') {
          widget.onCourseCountChanged?.call(list.length);
        }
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
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Material(
                      color: selected ? SeniorTheme.ink : SeniorTheme.surface,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          setState(() => _selectedCategory = dbValue);
                          _loadCourses();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: selected
                                  ? SeniorTheme.ink
                                  : SeniorTheme.border,
                              width: 1.2,
                            ),
                          ),
                          child: Text(
                            shortLabel,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : SeniorTheme.ink,
                            ),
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
          return _MagazineCourseCard(
            course: course,
            onTap: () => _openDetail(course),
          );
        },
      ),
    );
  }
}

/// Clean, warm editorial course card:
/// - Cover photo with ONE crisp status pill (zero badge clutter)
/// - Category + Online/實體 eyebrow line above title
/// - Highlighted date box & visual seat progress bar
/// - Big 58dp primary CTA button
class _MagazineCourseCard extends StatelessWidget {
  const _MagazineCourseCard({
    required this.course,
    required this.onTap,
  });

  final Course course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final (pillBg, pillFg, pillIcon, pillText, barColor, ctaText) =
        course.isEnrolled
            ? (
                SeniorTheme.enrolledBg,
                SeniorTheme.enrolledFg,
                Icons.check_circle_rounded,
                '您已報名',
                SeniorTheme.enrolledFg,
                '查看報名詳情',
              )
            : course.isFull
                ? (
                    SeniorTheme.fullBg,
                    SeniorTheme.fullFg,
                    Icons.block_rounded,
                    '已額滿',
                    SeniorTheme.fullFg,
                    '查看課程介紹',
                  )
                : course.remainingSeats <= 3
                    ? (
                        SeniorTheme.warningBg,
                        SeniorTheme.warningFg,
                        Icons.local_fire_department_rounded,
                        '剩 ${course.remainingSeats} 名額',
                        const Color(0xFFD97706),
                        '看詳情・報名',
                      )
                    : (
                        SeniorTheme.availableBg,
                        SeniorTheme.availableFg,
                        Icons.event_seat_rounded,
                        '可報名・剩 ${course.remainingSeats} 名',
                        SeniorTheme.availableFg,
                        '看詳情・報名',
                      );

    final fillRatio = course.capacity > 0
        ? (course.enrolledCount / course.capacity).clamp(0.0, 1.0)
        : 0.0;

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: SeniorTheme.border, width: 1),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cover photo with ONE crisp status pill
            Stack(
              children: [
                _CoverVisual(
                  imageUrl: course.coverImageUrl,
                  category: course.category,
                ),
                Positioned(
                  top: 14,
                  left: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(pillIcon, size: 19, color: pillFg),
                        const SizedBox(width: 6),
                        Text(
                          pillText,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: pillFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Clean eyebrow metadata + unmistakable Price Pill (免費 / NT$ XXX)
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Text(
                          '${course.category}  ・  ${course.isOnline ? "線上" : "實體"}'
                          '${course.isRecurring ? "  ・  期課 ${course.totalSessions} 堂" : ""}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: SeniorTheme.primary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: course.isFree
                                ? SeniorTheme.availableBg
                                : SeniorTheme.primarySoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            course.priceLabel,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: course.isFree
                                  ? SeniorTheme.availableFg
                                  : SeniorTheme.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    course.title,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 14),
                  // Clean tinted Date Callout Strip
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: SeniorTheme.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.calendar_month_rounded,
                            size: 22,
                            color: SeniorTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormatters.primaryCourseSchedule(course),
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: SeniorTheme.ink,
                                ),
                              ),
                              if (DateFormatters.recurringRangeLine(course) !=
                                  null) ...[
                                const SizedBox(height: 3),
                                Text(
                                  DateFormatters.recurringRangeLine(course)!,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: SeniorTheme.primaryDark,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _ConciseInfoRow(
                    icon: course.isOnline
                        ? Icons.videocam_rounded
                        : Icons.location_on_rounded,
                    text: course.isOnline ? '線上視訊上課' : course.locationOrLink,
                  ),
                  const SizedBox(height: 8),
                  _ConciseInfoRow(
                    icon: Icons.person_rounded,
                    text: course.instructorName,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          '已報名 ${course.enrolledCount} / ${course.capacity} 人',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: SeniorTheme.inkSecondary,
                          ),
                        ),
                        Text(
                          course.isFull
                              ? '名額已滿'
                              : '尚餘 ${course.remainingSeats} 名',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: pillFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: fillRatio,
                      minHeight: 8,
                      backgroundColor: const Color(0xFFECEEF2),
                      valueColor: AlwaysStoppedAnimation<Color>(barColor),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: course.isEnrolled
                        ? OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: SeniorTheme.enrolledFg,
                              side: const BorderSide(
                                color: SeniorTheme.enrolledFg,
                                width: 1.8,
                              ),
                            ),
                            onPressed: onTap,
                            child: Text(ctaText),
                          )
                        : course.isFull
                            ? OutlinedButton(
                                onPressed: onTap,
                                child: Text(ctaText),
                              )
                            : ElevatedButton(
                                onPressed: onTap,
                                child: Text(ctaText),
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
      height: 180,
      width: double.infinity,
      color: SeniorTheme.primarySoft,
      alignment: Alignment.center,
      child: const Icon(
        Icons.menu_book_rounded,
        size: 52,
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
      height: 190,
      width: double.infinity,
      child: Image.network(
        imageUrl!,
        fit: BoxFit.cover,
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Icon(icon, size: 21, color: SeniorTheme.inkSecondary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      ],
    );
  }
}
