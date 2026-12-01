import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/core/utils/share_helper.dart';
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
  static const _workflowTabs = [
    ('all', '全部'),
    ('action', '待處理'),
    ('live', '進行中'),
    ('draft', '草稿'),
    ('archive', '已結束 / 封存'),
  ];

  static const _categoryFilters = [
    '全部',
    '數位科技',
    '運動保健',
    '藝文手作',
    '生活保健',
  ];

  static const _sortOptions = [
    ('attention', '優先處理'),
    ('starting_soon', '即將開課'),
    ('most_enrolled', '報名人數多'),
    ('low_fill', '招生偏低'),
    ('featured_first', '精選優先'),
  ];

  List<Course> _courses = [];
  String _selectedTab = 'all';
  String _selectedCategory = '全部';
  String _selectedSort = 'attention';
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  final Set<String> _togglingFeaturedIds = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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

  Future<void> _toggleFeatured(Course course) async {
    if (_togglingFeaturedIds.contains(course.id)) return;
    final nextValue = !course.isFeatured;
    setState(() => _togglingFeaturedIds.add(course.id));
    try {
      await widget.auth.api.updateCourse(course.id, {
        'isFeatured': nextValue,
        'status': course.status,
      });
      await _loadCourses();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextValue
                  ? '已將「${course.title}」設為首頁精選推薦 ⭐'
                  : '已取消「${course.title}」的首頁精選推薦',
            ),
            backgroundColor: nextValue ? SeniorTheme.primary : null,
          ),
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
    } finally {
      if (mounted) {
        setState(() => _togglingFeaturedIds.remove(course.id));
      }
    }
  }

  bool _matchesWorkflowTab(Course c, String tab, DateTime nowUtc) {
    final isUpcoming = c.effectiveEndTimeUtc.isAfter(nowUtc);
    return switch (tab) {
      'action' => c.isPendingReview || c.isNeedsRevision,
      'live' => c.isPublished && isUpcoming,
      'draft' => c.isDraft,
      'archive' => (c.isPublished && !isUpcoming) || c.isCancelled || c.isRejected,
      _ => true,
    };
  }

  static String _statusLabelForSearch(String status) => switch (status) {
        'published' => '已審核發布 已發布',
        'pending_review' => '待審核',
        'needs_revision' => '需修改',
        'rejected' => '已退件',
        'draft' => '草稿',
        'cancelled' => '已取消',
        _ => status,
      };

  List<Course> _applyFiltersAndSort() {
    final nowUtc = DateTime.now().toUtc();
    final terms = _searchQuery
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    final list = _courses.where((c) {
      if (!_matchesWorkflowTab(c, _selectedTab, nowUtc)) {
        return false;
      }
      if (_selectedCategory != '全部' && c.category != _selectedCategory) {
        return false;
      }
      if (terms.isNotEmpty) {
        final searchable = [
          c.title,
          c.instructorName,
          c.locationOrLink,
          c.category,
          c.description,
          _statusLabelForSearch(c.status),
          if (c.isPublished && !c.effectiveEndTimeUtc.isAfter(nowUtc))
            '已結束 歷史 封存',
          if (c.isFeatured) '精選 featured',
          if (c.isFree) '免費 free' else '付費',
          if (c.isOnline) '線上 視訊 online' else '實體',
          if (c.isRecurring) '期課 每週' else '單次',
        ].join(' ').toLowerCase();
        if (!terms.every(searchable.contains)) return false;
      }
      return true;
    }).toList();

    int attentionRank(Course c) {
      final isUpcoming = c.effectiveEndTimeUtc.isAfter(nowUtc);
      if (c.isPendingReview) return 0; // Needs approval right away
      if (c.isNeedsRevision) return 1; // Waiting on revision
      if (c.isPublished && isUpcoming) return 2; // Active upcoming class
      if (c.isDraft) return 3;
      if (c.isPublished) return 4; // Past completed class
      if (c.isRejected) return 5;
      return 6; // Cancelled
    }

    double fillRatio(Course c) =>
        c.capacity > 0 ? c.enrolledCount / c.capacity : 0.0;

    list.sort((a, b) {
      switch (_selectedSort) {
        case 'starting_soon':
          final aActive = !a.isCancelled && a.effectiveEndTimeUtc.isAfter(nowUtc) ? 0 : 1;
          final bActive = !b.isCancelled && b.effectiveEndTimeUtc.isAfter(nowUtc) ? 0 : 1;
          if (aActive != bActive) return aActive.compareTo(bActive);
          return a.startTime.compareTo(b.startTime);

        case 'most_enrolled':
          final cntCmp = b.enrolledCount.compareTo(a.enrolledCount);
          if (cntCmp != 0) return cntCmp;
          final ratioCmp = fillRatio(b).compareTo(fillRatio(a));
          if (ratioCmp != 0) return ratioCmp;
          return a.startTime.compareTo(b.startTime);

        case 'low_fill':
          final aPromotable = a.isPublished && a.effectiveEndTimeUtc.isAfter(nowUtc) ? 0 : 1;
          final bPromotable = b.isPublished && b.effectiveEndTimeUtc.isAfter(nowUtc) ? 0 : 1;
          if (aPromotable != bPromotable) return aPromotable.compareTo(bPromotable);
          final ratioCmp = fillRatio(a).compareTo(fillRatio(b));
          if (ratioCmp != 0) return ratioCmp;
          return a.startTime.compareTo(b.startTime);

        case 'featured_first':
          if (a.isFeatured != b.isFeatured) return a.isFeatured ? -1 : 1;
          return a.startTime.compareTo(b.startTime);

        case 'attention':
        default:
          final rankCmp = attentionRank(a).compareTo(attentionRank(b));
          if (rankCmp != 0) return rankCmp;
          return a.startTime.compareTo(b.startTime);
      }
    });

    return list;
  }

  Widget _buildSearchField({required bool isWide}) {
    return SizedBox(
      width: isWide ? 240 : double.infinity,
      height: 40,
      child: TextField(
        controller: _searchCtrl,
        onChanged: (val) => setState(() => _searchQuery = val),
        textInputAction: TextInputAction.search,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: SeniorTheme.ink,
        ),
        decoration: InputDecoration(
          hintText: '搜尋課程、老師、地點…',
          hintStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: SeniorTheme.inkSecondary,
          ),
          filled: true,
          fillColor: SeniorTheme.background,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 9,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 19,
            color: SeniorTheme.inkSecondary,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 36,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  tooltip: '清除搜尋',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _searchQuery = '');
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: SeniorTheme.inkSecondary,
                  ),
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: SeniorTheme.border, width: 1.1),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: SeniorTheme.border, width: 1.1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(
              color: SeniorTheme.primary,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 840;
    final nowUtc = DateTime.now().toUtc();
    final tabCounts = <String, int>{
      for (final tab in _workflowTabs)
        tab.$1: _courses
            .where((c) => _matchesWorkflowTab(c, tab.$1, nowUtc))
            .length,
    };
    final totalEnrolled =
        _courses.fold<int>(0, (sum, c) => sum + c.enrolledCount);

    final filteredCourses = _applyFiltersAndSort();
    final hasActiveFilters = _selectedCategory != '全部' ||
        _selectedSort != 'attention' ||
        _searchQuery.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '課程管理後台',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 14 : 10,
                  vertical: 6,
                ),
                textStyle: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () => _openCreateOrEdit(),
              icon: const Icon(Icons.upload_rounded, size: 18),
              label: Text(isWide ? '上傳課程' : '上傳'),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: '查看公開課程頁',
            onPressed: () {
              widget.auth.markInitialAdminRedirectDone();
              Navigator.of(context).pushReplacementNamed('/');
            },
            icon: const Icon(Icons.public_rounded, size: 24),
          ),
          IconButton(
            tooltip: '重新整理',
            onPressed: _loadCourses,
            icon: const Icon(Icons.refresh_rounded, size: 24),
          ),
          if (isWide)
            TextButton.icon(
              onPressed: () async {
                await widget.auth.logout();
                if (!context.mounted) return;
                Navigator.of(context).pushReplacementNamed('/');
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('登出', style: TextStyle(fontSize: 16)),
            )
          else
            IconButton(
              tooltip: '登出',
              onPressed: () async {
                await widget.auth.logout();
                if (!context.mounted) return;
                Navigator.of(context).pushReplacementNamed('/');
              },
              icon: const Icon(Icons.logout_rounded, size: 24),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          // Enterprise Sticky Header: Row 1 = Workflow Tabs, Row 2 = Search + Attributes
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: SeniorTheme.surface,
              border: Border(
                bottom: BorderSide(color: SeniorTheme.border, width: 1),
              ),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Row 1: Primary Workflow Tabs (clean underline style) + slim KPI
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: _workflowTabs.map((tab) {
                                  final (key, label) = tab;
                                  final count = tabCounts[key] ?? 0;
                                  final isActionAlert =
                                      key == 'action' && count > 0;
                                  return _WorkflowTabButton(
                                    label: label,
                                    count: count,
                                    selected: _selectedTab == key,
                                    alert: isActionAlert,
                                    onTap: () => setState(() {
                                      _selectedTab = key;
                                      if (key == 'live' &&
                                          _selectedSort == 'attention') {
                                        _selectedSort = 'starting_soon';
                                      } else if (key == 'all' ||
                                          key == 'action') {
                                        _selectedSort = 'attention';
                                      }
                                    }),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                          if (isWide) ...[
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: SeniorTheme.background,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: SeniorTheme.border,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.groups_rounded,
                                    size: 16,
                                    color: SeniorTheme.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '總報名 $totalEnrolled 人次',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: SeniorTheme.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: SeniorTheme.border),
                    // Row 2: Secondary Attribute Toolbar (Search + Category + Sort only)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _buildSearchField(isWide: isWide),
                          _ToolbarDropdown<String>(
                            icon: Icons.category_outlined,
                            prefix: '分類：',
                            value: _selectedCategory,
                            highlighted: _selectedCategory != '全部',
                            items: _categoryFilters
                                .map(
                                  (cat) => DropdownMenuItem<String>(
                                    value: cat,
                                    child: Text(cat),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _selectedCategory = val),
                          ),
                          _ToolbarDropdown<String>(
                            icon: Icons.swap_vert_rounded,
                            prefix: '排序：',
                            value: _selectedSort,
                            highlighted: false,
                            items: _sortOptions
                                .map(
                                  (opt) => DropdownMenuItem<String>(
                                    value: opt.$1,
                                    child: Text(opt.$2),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _selectedSort = val),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '顯示 ${filteredCourses.length} 堂',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: SeniorTheme.inkSecondary,
                              ),
                            ),
                          ),
                          if (hasActiveFilters)
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _selectedCategory = '全部';
                                  _selectedSort = _selectedTab == 'live'
                                      ? 'starting_soon'
                                      : 'attention';
                                });
                              },
                              icon: const Icon(
                                Icons.restart_alt_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                '重設',
                                style: TextStyle(fontSize: 14),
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
          // Scrollable Course List (~85% of viewport!)
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadCourses,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 18),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _buildTableArea(filteredCourses),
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
              '這個篩選條件下目前沒有課程。',
              style: TextStyle(fontSize: 18, color: SeniorTheme.inkSecondary),
            ),
          ),
        ),
      );
    }

    final nowUtc = DateTime.now().toUtc();

    return Column(
      children: rows.map((course) {
        final isEnded = course.isPublished &&
            !course.effectiveEndTimeUtc.isAfter(nowUtc);
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Card(
            color: isEnded ? const Color(0xFFF1F5F9) : SeniorTheme.surface,
            shape: isEnded
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(
                      color: Color(0xFF94A3B8),
                      width: 1.4,
                    ),
                  )
                : null,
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
                          _StatusPill(
                            status: course.status,
                            isEnded: isEnded,
                          ),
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
                          if (!course.isCancelled &&
                              !course.isRejected &&
                              !isEnded)
                            _FeaturedTogglePill(
                              isFeatured: course.isFeatured,
                              loading: _togglingFeaturedIds.contains(course.id),
                              onTap: () => _toggleFeatured(course),
                            )
                          else if (course.isFeatured)
                            const _MetaPill(
                              label: '⭐ 精選',
                              backgroundColor: Color(0xFFFEF3C7),
                              foregroundColor: Color(0xFF92400E),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    course.title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: isEnded
                          ? const Color(0xFF475569)
                          : SeniorTheme.ink,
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
                      if (course.isPublished && !isEnded)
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
                          onPressed: () async {
                            final url = ShareHelper.courseDirectUrl(course.id);
                            await Clipboard.setData(ClipboardData(text: url));
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '已複製「${course.title}」的直接連結，可貼到 LINE 群組宣傳！',
                                ),
                                backgroundColor: SeniorTheme.primary,
                              ),
                            );
                          },
                          icon: const Icon(Icons.share_rounded, size: 20),
                          label: const Text('複製連結'),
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

class _ToolbarDropdown<T> extends StatelessWidget {
  const _ToolbarDropdown({
    required this.icon,
    required this.prefix,
    required this.value,
    required this.items,
    required this.onChanged,
    this.highlighted = false,
  });

  final IconData icon;
  final String prefix;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T> onChanged;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final borderColor = highlighted ? SeniorTheme.primary : SeniorTheme.border;
    final bgColor = highlighted ? SeniorTheme.primarySoft : SeniorTheme.background;
    final fgColor = highlighted ? SeniorTheme.primary : SeniorTheme.ink;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: 1.1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: highlighted ? fgColor : SeniorTheme.inkSecondary),
          const SizedBox(width: 6),
          Text(
            prefix,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: highlighted ? fgColor : SeniorTheme.inkSecondary,
            ),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isDense: true,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: highlighted ? fgColor : SeniorTheme.inkSecondary,
              ),
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: fgColor,
              ),
              items: items,
              onChanged: (next) {
                if (next != null) onChanged(next);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkflowTabButton extends StatelessWidget {
  const _WorkflowTabButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.alert = false,
  });

  final String label;
  final int count;
  final bool selected;
  final bool alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = SeniorTheme.primary;
    final badgeBg = alert
        ? SeniorTheme.warningBg
        : (selected ? SeniorTheme.primarySoft : SeniorTheme.background);
    final badgeFg = alert
        ? SeniorTheme.warningFg
        : (selected ? activeColor : SeniorTheme.inkSecondary);

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? activeColor : Colors.transparent,
              width: 2.8,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? activeColor : SeniorTheme.inkSecondary,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: badgeFg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedTogglePill extends StatelessWidget {
  const _FeaturedTogglePill({
    required this.isFeatured,
    required this.loading,
    required this.onTap,
  });

  final bool isFeatured;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = isFeatured ? const Color(0xFFFEF3C7) : SeniorTheme.surface;
    final fg =
        isFeatured ? const Color(0xFF92400E) : SeniorTheme.inkSecondary;
    final border =
        isFeatured ? const Color(0xFFF59E0B) : SeniorTheme.cardBorder;

    return Tooltip(
      message: isFeatured ? '點擊取消首頁精選' : '點擊設為首頁精選推薦',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: loading ? null : onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: border, width: 1.2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fg,
                    ),
                  )
                else
                  Icon(
                    isFeatured ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 16,
                    color: isFeatured ? const Color(0xFFD97706) : fg,
                  ),
                const SizedBox(width: 4),
                Text(
                  isFeatured ? '已精選' : '設為精選',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: fg,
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
  const _StatusPill({
    required this.status,
    this.isEnded = false,
  });

  final String status;
  final bool isEnded;

  @override
  Widget build(BuildContext context) {
    late final Color bg;
    late final Color fg;
    late final String label;
    IconData? icon;

    if (status == 'published' && isEnded) {
      bg = const Color(0xFF334155);
      fg = Colors.white;
      label = '已結束';
      icon = Icons.history_rounded;
    } else {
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
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              height: 1.2,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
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
