import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/models/course.dart';

class SeniorCatalogScreen extends StatefulWidget {
  const SeniorCatalogScreen({
    required this.auth,
    required this.refreshSignal,
    required this.onEnrollmentChanged,
    this.resetSignal = 0,
    this.onCourseCountChanged,
    super.key,
  });

  final AuthController auth;
  final int refreshSignal;
  final int resetSignal;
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

  static const _sortOptions = [
    ('recommended', '為您推薦', '精選與適合您的課程', Icons.auto_awesome_rounded),
    ('soonest', '近期開課', '最快開始的課程排前面', Icons.schedule_rounded),
    (
      'popular',
      '熱門課程',
      '最多學員報名的課程',
      Icons.local_fire_department_rounded,
    ),
    (
      'free_first',
      '免費優先',
      '免費課程優先顯示',
      Icons.volunteer_activism_rounded,
    ),
  ];

  String get _selectedSortLabel {
    for (final opt in _sortOptions) {
      if (opt.$1 == _selectedSort) return opt.$2;
    }
    return '為您推薦';
  }

  String _selectedCategory = '全部';
  String _selectedSort = 'recommended';
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  String _searchQuery = '';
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
    if (oldWidget.resetSignal != widget.resetSignal) {
      _resetToDefaultHome();
      return;
    }
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _loadCourses();
    }
  }

  void _resetToDefaultHome() {
    _searchCtrl.clear();
    setState(() {
      _searchQuery = '';
      _selectedCategory = '全部';
      _selectedSort = 'recommended';
    });
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
    _loadCourses();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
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
      final list = await widget.auth.api.fetchCourses(
        category: _selectedCategory,
        sort: _selectedSort,
      );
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

  Future<void> _openSortSheet() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SeniorTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: SeniorTheme.cardBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '課程排序方式',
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
                ..._sortOptions.map((opt) {
                  final (value, label, subtitle, icon) = opt;
                  final isSelected = value == _selectedSort;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: isSelected
                          ? SeniorTheme.primarySoft
                          : SeniorTheme.background,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.of(ctx).pop(value),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? SeniorTheme.primary
                                  : SeniorTheme.border,
                              width: isSelected ? 1.8 : 1.1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? SeniorTheme.primary
                                      : SeniorTheme.surface,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  icon,
                                  size: 22,
                                  color: isSelected
                                      ? Colors.white
                                      : SeniorTheme.primary,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? SeniorTheme.primary
                                            : SeniorTheme.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      subtitle,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                        color: SeniorTheme.inkSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                const Icon(
                                  Icons.check_circle_rounded,
                                  size: 26,
                                  color: SeniorTheme.primary,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (picked != null && picked != _selectedSort) {
      setState(() => _selectedSort = picked);
      await _loadCourses();
    }
  }

  Future<void> _openDetail(Course course) async {
    final changed = await Navigator.of(context).pushNamed<bool>(
      '/courses/${course.id}',
      arguments: course,
    );
    if (changed == true) {
      widget.onEnrollmentChanged();
      await _loadCourses();
    }
  }

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return '早安';
    if (hour >= 12 && hour < 18) return '午安';
    return '晚安';
  }

  List<Course> _filteredCourses() {
    final terms = _searchQuery
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (terms.isEmpty) return _courses;
    return _courses.where((c) {
      final searchable = [
        c.title,
        c.instructorName,
        c.locationOrLink,
        c.category,
        c.description,
        if (c.isFeatured) '精選 featured',
        if (c.isFree) '免費 free' else '付費',
        if (c.isOnline) '線上 視訊 online' else '實體',
        if (c.isRecurring) '期課 每週' else '單次',
        if (c.isEnrolled) '已報名',
        if (c.isFull) '額滿 已滿',
      ].join(' ').toLowerCase();
      return terms.every(searchable.contains);
    }).toList();
  }

  Widget _buildSearchField({required bool isWide}) {
    return SizedBox(
      height: 42,
      child: TextField(
        controller: _searchCtrl,
        onChanged: (val) => setState(() => _searchQuery = val),
        textInputAction: TextInputAction.search,
        style: const TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
          color: SeniorTheme.ink,
        ),
        decoration: InputDecoration(
          hintText: isWide ? '搜尋課程、老師或地點…' : '搜尋課程、老師…',
          hintStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: SeniorTheme.inkSecondary,
          ),
          filled: true,
          fillColor: SeniorTheme.background,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: SeniorTheme.inkSecondary,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 38,
            minHeight: 38,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  tooltip: '清除搜尋',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _searchQuery = '');
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: SeniorTheme.inkSecondary,
                  ),
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(999),
            borderSide: const BorderSide(color: SeniorTheme.border, width: 1.2),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(999),
            borderSide: const BorderSide(color: SeniorTheme.border, width: 1.2),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(999),
            borderSide: const BorderSide(
              color: SeniorTheme.primary,
              width: 1.6,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryStrip({bool compact = false}) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _categories.map((entry) {
          final (dbValue, shortLabel) = entry;
          final selected = dbValue == _selectedCategory;
          final (catBg, catFg, catSolid, catIcon) =
              SeniorTheme.categoryStyle(dbValue);
          return Padding(
            padding: const EdgeInsets.only(right: 8),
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
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 14 : 17,
                    vertical: compact ? 8 : 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? catSolid
                          : catFg.withValues(alpha: 0.28),
                      width: 1.3,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        catIcon,
                        size: compact ? 16.5 : 18,
                        color: selected ? Colors.white : catFg,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        shortLabel,
                        style: TextStyle(
                          fontSize: compact ? 15.5 : 17.5,
                          fontWeight: FontWeight.w800,
                          color: selected ? Colors.white : catFg,
                          height: 1.15,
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
    );
  }

  Widget _buildSortButton({bool compact = false}) {
    return Material(
      color: SeniorTheme.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: _openSortSheet,
        child: Container(
          height: 42,
          padding: EdgeInsets.symmetric(horizontal: compact ? 11 : 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: SeniorTheme.cardBorder, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.swap_vert_rounded,
                size: 18,
                color: SeniorTheme.primary,
              ),
              const SizedBox(width: 4),
              Text(
                compact ? _selectedSortLabel : '排序：$_selectedSortLabel',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: SeniorTheme.ink,
                  height: 1.15,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 19,
                color: SeniorTheme.inkSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _centered({required double maxWidth, required Widget child}) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 840;
    final maxWidth = isWide ? 1080.0 : 720.0;
    final user = widget.auth.user;
    final greeting = _timeGreeting();
    final headlineText =
        user != null ? '$greeting，${user.displayName}' : '$greeting，歡迎來上課';
    final visibleCourses = _filteredCourses();
    final hasSearch = _searchQuery.trim().isNotEmpty;
    final subtitleText = hasSearch
        ? '搜尋「${_searchQuery.trim()}」找到 ${visibleCourses.length} 堂課程'
        : (!_loading
            ? '目前有 ${visibleCourses.length} 堂課程開放報名，輕鬆一鍵報名'
            : '挑選喜歡的社區好課，輕鬆一鍵報名');

    final items = <Widget>[
      // Scrollable editorial greeting header (scrolls away cleanly)
      _centered(
        maxWidth: maxWidth,
        child: Padding(
          padding: EdgeInsets.only(top: isWide ? 22 : 16, bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                headlineText,
                style: TextStyle(
                  fontSize: isWide ? 26 : 24,
                  fontWeight: FontWeight.w700,
                  color: SeniorTheme.ink,
                  letterSpacing: 0.3,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitleText,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w500,
                  color: SeniorTheme.inkSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    ];

    // Body content (loading / error / empty / responsive 1-col or 2-col cards)
    if (_loading && _courses.isEmpty) {
      items.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 80),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    } else if (_error != null) {
      items.add(
        _centered(
          maxWidth: 520,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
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
        ),
      );
    } else if (visibleCourses.isEmpty) {
      items.add(
        _centered(
          maxWidth: maxWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 64),
            child: Column(
              children: [
                Icon(
                  hasSearch
                      ? Icons.search_off_rounded
                      : Icons.event_available_rounded,
                  size: 64,
                  color: SeniorTheme.inkSecondary,
                ),
                const SizedBox(height: 16),
                Text(
                  hasSearch
                      ? '找不到符合「${_searchQuery.trim()}」的課程'
                      : '目前沒有課程',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (hasSearch || _selectedCategory != '全部') ...[
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {
                        _searchQuery = '';
                        _selectedCategory = '全部';
                      });
                      _loadCourses();
                    },
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: const Text('顯示全部課程'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    } else if (isWide) {
      // Responsive 2-column rows on desktop/webpage (never clips at any font scale)
      for (var i = 0; i < visibleCourses.length; i += 2) {
        final left = visibleCourses[i];
        final right =
            i + 1 < visibleCourses.length ? visibleCourses[i + 1] : null;
        items.add(
          _centered(
            maxWidth: maxWidth,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: RepaintBoundary(
                        child: _MagazineCourseCard(
                          course: left,
                          stretchFooter: true,
                          onTap: () => _openDetail(left),
                        ),
                      ),
                    ),
                    const SizedBox(width: 22),
                    Expanded(
                      child: right != null
                          ? RepaintBoundary(
                              child: _MagazineCourseCard(
                                course: right,
                                stretchFooter: true,
                                onTap: () => _openDetail(right),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
    } else {
      // Single-column layout on mobile phones
      for (final course in visibleCourses) {
        items.add(
          _centered(
            maxWidth: maxWidth,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: RepaintBoundary(
                child: _MagazineCourseCard(
                  course: course,
                  onTap: () => _openDetail(course),
                ),
              ),
            ),
          ),
        );
      }
    }

    items.add(const SizedBox(height: 24));

    return Column(
      children: [
        // Sticky Search + Category Filter + Sort Bar (always visible when scrolling!)
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: SeniorTheme.surface,
            border: Border(
              bottom: BorderSide(color: SeniorTheme.border, width: 1),
            ),
          ),
          child: _centered(
            maxWidth: maxWidth,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: isWide ? 10 : 8),
              child: isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 260,
                          child: _buildSearchField(isWide: true),
                        ),
                        const SizedBox(width: 14),
                        Expanded(child: _buildCategoryStrip(compact: true)),
                        const SizedBox(width: 12),
                        _buildSortButton(compact: false),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(child: _buildSearchField(isWide: false)),
                            const SizedBox(width: 8),
                            _buildSortButton(compact: true),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: _buildCategoryStrip(compact: true),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadCourses,
            child: ListView(
              controller: _scrollCtrl,
              physics: const AlwaysScrollableScrollPhysics(),
              children: items,
            ),
          ),
        ),
      ],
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
    this.stretchFooter = false,
  });

  final Course course;
  final VoidCallback onTap;
  final bool stretchFooter;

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

    final scheduleText = DateFormatters.primaryCourseSchedule(course);
    final recurringRange = DateFormatters.recurringRangeLine(course);

    final cardBody = Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Crisp, airy Traditional Chinese Course Title
          Text(
            course.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 21.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF111827),
              height: 1.38,
              letterSpacing: 0.25,
            ),
          ),
          const SizedBox(height: 12),
          // 2. Calm, quiet supporting metadata (never competes with title)
          _ConciseInfoRow(
            icon: Icons.calendar_today_rounded,
            text: scheduleText,
          ),
          if (recurringRange != null) ...[
            const SizedBox(height: 5),
            _ConciseInfoRow(
              icon: Icons.date_range_rounded,
              text: '期間：$recurringRange',
            ),
          ],
          const SizedBox(height: 5),
          _ConciseInfoRow(
            icon: course.isOnline
                ? Icons.videocam_outlined
                : Icons.place_outlined,
            text: course.isOnline
                ? '線上視訊上課'
                : '實體・${course.locationOrLink}',
          ),
          if (stretchFooter) const Spacer(),
          const SizedBox(height: 16),
          const Divider(height: 1, color: SeniorTheme.border),
          const SizedBox(height: 12),
          // 3. Refined Price + Seat status on left, clean CTA on right
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (course.isFree)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE7F5EE),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '免費參加',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                            height: 1.2,
                            color: Color(0xFF1E6B4B),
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
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: SeniorTheme.inkSecondary,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${course.priceTwd}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                              letterSpacing: 0.2,
                              color: Color(0xFF111827),
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, size: 15.5, color: statusColor),
                        const SizedBox(width: 4),
                        Text(
                          statusText,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.15,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (course.isEnrolled || course.isFull)
                  OutlinedButton(
                    onPressed: onTap,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(108, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 9,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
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
                      minimumSize: const Size(120, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 9,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                    child: Text(ctaText),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    return Card(
      color: SeniorTheme.surface,
      clipBehavior: Clip.antiAlias,
      elevation: course.isEnrolled ? 2.5 : 1.5,
      shadowColor: const Color(0x160F172A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: course.isEnrolled
              ? SeniorTheme.enrolledAccent
              : SeniorTheme.border,
          width: course.isEnrolled ? 2.5 : 0.9,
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
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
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
                      if (course.isFeatured && !course.isEnrolled) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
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
                                size: 14,
                                color: Color(0xFFB45309),
                              ),
                              SizedBox(width: 3),
                              Text(
                                '精選',
                                style: TextStyle(
                                  fontSize: 13,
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
              ],
            ),
            if (stretchFooter) Expanded(child: cardBody) else cardBody,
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
