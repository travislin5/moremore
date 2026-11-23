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
  static const _categories = ['全部', '數位科技', '運動保健', '藝文手作', '生活保健'];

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
        SizedBox(
          height: 70,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            itemCount: _categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final cat = _categories[index];
              final selected = cat == _selectedCategory;
              return ChoiceChip(
                label: Text(
                  cat,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : SeniorTheme.ink,
                  ),
                ),
                selected: selected,
                selectedColor: SeniorTheme.primary,
                backgroundColor: SeniorTheme.surface,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                side: BorderSide(
                  color: selected ? SeniorTheme.primary : SeniorTheme.border,
                  width: 1.5,
                ),
                onSelected: (_) {
                  setState(() => _selectedCategory = cat);
                  _loadCourses();
                },
              );
            },
          ),
        ),
        Expanded(
          child: _buildBody(),
        ),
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
                _error!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _loadCourses,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('重新載入'),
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
              '目前這個分類還沒有開放報名的課程喔！',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCourses,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        itemCount: _courses.length,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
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

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CourseCoverBanner(
              imageUrl: course.coverImageUrl,
              category: course.category,
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _SeatStatusBadge(course: course),
                      Chip(
                        label: Text(
                          course.isOnline ? '線上課程' : '實體教室',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        visualDensity: VisualDensity.comfortable,
                        backgroundColor: SeniorTheme.background,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    course.title,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  _InfoRow(
                    icon: Icons.person_outline_rounded,
                    text: '講師：${course.instructorName}',
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.calendar_today_rounded,
                    text: DateFormatters.courseSchedule(
                      course.startTime,
                      course.endTime,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: course.isOnline
                        ? Icons.videocam_outlined
                        : Icons.location_on_outlined,
                    text: course.locationOrLink,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: onTap,
                      child: const Text('查看課程詳情與報名'),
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

class _CourseCoverBanner extends StatelessWidget {
  const _CourseCoverBanner({
    required this.imageUrl,
    required this.category,
  });

  final String? imageUrl;
  final String category;

  @override
  Widget build(BuildContext context) {
    Widget fallback() => Container(
          height: 160,
          color: SeniorTheme.primaryDark,
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.menu_book_rounded, size: 48, color: Colors.white),
              const SizedBox(height: 8),
              Text(
                category,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        );

    if (imageUrl == null || imageUrl!.isEmpty) {
      return fallback();
    }

    return SizedBox(
      height: 170,
      child: Image.network(
        imageUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback(),
      ),
    );
  }
}

class _SeatStatusBadge extends StatelessWidget {
  const _SeatStatusBadge({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    late final Color bg;
    late final Color fg;
    late final IconData icon;
    late final String label;

    if (course.isEnrolled) {
      bg = SeniorTheme.enrolledBg;
      fg = SeniorTheme.enrolledFg;
      icon = Icons.check_circle_rounded;
      label = '您已報名';
    } else if (course.isFull) {
      bg = SeniorTheme.fullBg;
      fg = SeniorTheme.fullFg;
      icon = Icons.block_rounded;
      label = '已額滿';
    } else {
      bg = SeniorTheme.availableBg;
      fg = SeniorTheme.availableFg;
      icon = Icons.event_seat_rounded;
      label = '尚餘 ${course.remainingSeats} 個名額';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withOpacity(0.35), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22, color: fg),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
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
