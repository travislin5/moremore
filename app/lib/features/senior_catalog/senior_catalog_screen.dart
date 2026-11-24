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
    super.key,
  });

  final AuthController auth;
  final int refreshSignal;
  final VoidCallback onEnrollmentChanged;

  @override
  State<SeniorCatalogScreen> createState() => _SeniorCatalogScreenState();
}

class _SeniorCatalogScreenState extends State<SeniorCatalogScreen> {
  // Short labels on UI mapped to DB category values so chips never crowd or clip.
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
        // Overflow-proof category bar (no fixed height — grows naturally with large fonts)
        Container(
          width: double.infinity,
          color: SeniorTheme.surface,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _categories.map((entry) {
                final (dbValue, shortLabel) = entry;
                final selected = dbValue == _selectedCategory;
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: ChoiceChip(
                    label: Text(
                      shortLabel,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: selected ? Colors.white : SeniorTheme.ink,
                      ),
                    ),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: SeniorTheme.primary,
                    backgroundColor: SeniorTheme.background,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    side: BorderSide(
                      color:
                          selected ? SeniorTheme.primary : SeniorTheme.cardBorder,
                      width: 1.6,
                    ),
                    onSelected: (_) {
                      setState(() => _selectedCategory = dbValue);
                      _loadCourses();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const Divider(height: 1, color: SeniorTheme.border),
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        itemCount: _courses.length,
        separatorBuilder: (_, __) => const SizedBox(height: 18),
        itemBuilder: (context, index) {
          final course = _courses[index];
          return _SeniorCourseCard(
            course: course,
            onTap: () => _openDetail(course),
          );
        },
      ),
    );
  }
}

class _SeniorCourseCard extends StatelessWidget {
  const _SeniorCourseCard({
    required this.course,
    required this.onTap,
  });

  final Course course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    // High-contrast full-width status banner across the top of each card.
    final (bandBg, bandFg, bandIcon, bandText, ctaText) = course.isEnrolled
        ? (
            SeniorTheme.enrolledBg,
            SeniorTheme.enrolledFg,
            Icons.check_circle_rounded,
            '您已報名',
            '查看報名詳情',
          )
        : course.isFull
            ? (
                SeniorTheme.fullBg,
                SeniorTheme.fullFg,
                Icons.block_rounded,
                '已額滿',
                '查看課程介紹',
              )
            : course.remainingSeats <= 3
                ? (
                    SeniorTheme.warningBg,
                    SeniorTheme.warningFg,
                    Icons.local_fire_department_rounded,
                    '剩 ${course.remainingSeats} 名額',
                    '看詳情・報名',
                  )
                : (
                    SeniorTheme.availableBg,
                    SeniorTheme.availableFg,
                    Icons.event_seat_rounded,
                    '可報名・剩 ${course.remainingSeats} 名',
                    '看詳情・報名',
                  );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Instant-recognition color status header
            Container(
              color: bandBg,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Icon(bandIcon, size: 24, color: bandFg),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      bandText,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: bandFg,
                      ),
                    ),
                  ),
                  Text(
                    course.isOnline ? '線上' : '實體',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: bandFg,
                    ),
                  ),
                ],
              ),
            ),
            if (course.coverImageUrl != null &&
                course.coverImageUrl!.isNotEmpty)
              SizedBox(
                height: 150,
                child: Image.network(
                  course.coverImageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.title,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 14),
                  _ConciseInfoRow(
                    icon: Icons.calendar_today_rounded,
                    text: DateFormatters.seniorCompactSchedule(
                      course.startTime,
                      course.endTime,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ConciseInfoRow(
                    icon: course.isOnline
                        ? Icons.videocam_rounded
                        : Icons.location_on_rounded,
                    text: course.isOnline ? '線上視訊上課' : course.locationOrLink,
                  ),
                  const SizedBox(height: 10),
                  _ConciseInfoRow(
                    icon: Icons.person_rounded,
                    text: course.instructorName,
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
                                width: 2,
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
          child: Icon(icon, size: 24, color: SeniorTheme.primary),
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
