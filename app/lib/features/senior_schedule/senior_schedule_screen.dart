import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/models/enrollment.dart';

class SeniorScheduleScreen extends StatefulWidget {
  const SeniorScheduleScreen({
    required this.auth,
    required this.refreshSignal,
    required this.onEnrollmentChanged,
    required this.onRequestLogin,
    super.key,
  });

  final AuthController auth;
  final int refreshSignal;
  final VoidCallback onEnrollmentChanged;
  final VoidCallback onRequestLogin;

  @override
  State<SeniorScheduleScreen> createState() => _SeniorScheduleScreenState();
}

class _SeniorScheduleScreenState extends State<SeniorScheduleScreen> {
  List<UserEnrollment> _items = [];
  String _tab = 'upcoming'; // upcoming | history
  bool _loading = false;
  String? _error;
  int _loadRequestId = 0;
  String? _loadedUserId;

  @override
  void initState() {
    super.initState();
    _loadedUserId = widget.auth.user?.id;
    widget.auth.addListener(_handleAuthChanged);
    _load();
  }

  @override
  void didUpdateWidget(covariant SeniorScheduleScreen oldWidget) {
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
      _load();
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
    // Invalidate any in-flight enrollment request from the previous account and
    // wipe previous user's schedule immediately so it can never flash for a new user.
    _loadRequestId++;
    if (!mounted) return;
    setState(() {
      _items = [];
      _tab = 'upcoming';
      _error = null;
      _loading = widget.auth.isAuthenticated;
    });
    if (widget.auth.isAuthenticated) {
      _load();
    }
  }

  Future<void> _load() async {
    final requestId = ++_loadRequestId;
    final requestUserId = widget.auth.user?.id;
    if (!widget.auth.isAuthenticated || requestUserId == null) {
      setState(() {
        _items = [];
        _loading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.auth.api.fetchMyEnrollments();
      if (!mounted ||
          requestId != _loadRequestId ||
          widget.auth.user?.id != requestUserId) {
        return;
      }
      setState(() => _items = list);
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

  /// Stacked full-width buttons so large fonts never collide or mis-tap.
  Future<void> _confirmCancel(UserEnrollment item) async {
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
              item.course.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: SeniorTheme.inkSecondary,
              ),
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

    try {
      await widget.auth.api.unenroll(item.course.id);
      widget.onEnrollmentChanged();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('已取消報名', style: TextStyle(fontSize: 18)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString(), style: const TextStyle(fontSize: 18)),
            backgroundColor: SeniorTheme.dangerFg,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.auth.isAuthenticated) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.event_note_rounded,
                  size: 72,
                  color: SeniorTheme.primary,
                ),
                const SizedBox(height: 16),
                const Text(
                  '登入查看我的課',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: SeniorTheme.ink,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  '登入後可看已報名的上課時間',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontSize: 19, color: SeniorTheme.inkSecondary),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: widget.onRequestLogin,
                  icon: const Icon(Icons.login_rounded, size: 28),
                  label: const Text('前往登入'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final upcoming = _items.where((i) => !i.isHistory).toList();
    final history = _items.where((i) => i.isHistory).toList()
      ..sort((a, b) => b.course.startTime.compareTo(a.course.startTime));

    final visibleItems = _tab == 'upcoming' ? upcoming : history;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '我的課程',
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                      color: SeniorTheme.ink,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '查看即將上課時間與學習紀錄',
                    style: TextStyle(
                      fontSize: 17,
                      color: SeniorTheme.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _ScheduleTabButton(
                          label: '即將上課 (${upcoming.length})',
                          selected: _tab == 'upcoming',
                          onTap: () => setState(() => _tab = 'upcoming'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ScheduleTabButton(
                          label: '歷史紀錄 (${history.length})',
                          selected: _tab == 'history',
                          onTap: () => setState(() => _tab = 'history'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(child: _buildListBody(visibleItems)),
          ],
        ),
      ),
    );
  }

  Widget _buildListBody(List<UserEnrollment> visibleItems) {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('載入失敗', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _load,
                  child: const Text('重新載入'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (visibleItems.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 50),
            Icon(
              _tab == 'upcoming'
                  ? Icons.event_note_rounded
                  : Icons.verified_rounded,
              size: 64,
              color: SeniorTheme.inkSecondary,
            ),
            const SizedBox(height: 16),
            Text(
              _tab == 'upcoming' ? '目前沒有即將上課的課程' : '還沒有已完成的上課紀錄',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              _tab == 'upcoming' ? '請點左下角「找課程」挑選' : '完成上課並點名後會顯示在這裡',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                color: SeniorTheme.inkSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        itemCount: visibleItems.length,
        separatorBuilder: (_, __) => const SizedBox(height: 18),
        itemBuilder: (context, index) {
          final item = visibleItems[index];
          final course = item.course;

          final (bandBg, bandFg, bandIcon, bandText, canCancel) =
              course.isCancelled
                  ? (
                      SeniorTheme.dangerBg,
                      SeniorTheme.dangerFg,
                      Icons.warning_amber_rounded,
                      '課程已取消',
                      !item.isHistory,
                    )
                  : item.isAttended
                      ? (
                          SeniorTheme.availableBg,
                          SeniorTheme.availableFg,
                          Icons.verified_rounded,
                          '已完成上課',
                          false,
                        )
                      : item.isNoShow
                          ? (
                              SeniorTheme.fullBg,
                              SeniorTheme.fullFg,
                              Icons.person_off_outlined,
                              '未出席',
                              false,
                            )
                          : item.hasEnded
                              ? (
                                  SeniorTheme.fullBg,
                                  SeniorTheme.fullFg,
                                  Icons.history_rounded,
                                  '課程已結束',
                                  false,
                                )
                              : (
                                  SeniorTheme.enrolledBg,
                                  SeniorTheme.enrolledFg,
                                  Icons.check_circle_rounded,
                                  '已報名・請準時出席',
                                  true,
                                );

          return Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: bandBg,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        course.title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        DateFormatters.primaryCourseSchedule(course),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      if (DateFormatters.recurringRangeLine(course) !=
                          null) ...[
                        const SizedBox(height: 4),
                        Text(
                          DateFormatters.recurringRangeLine(course)!,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: SeniorTheme.primaryDark,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        '${course.isOnline ? "線上：" : ""}${course.locationOrLink}',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        course.instructorName,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      if (item.isAttended && item.attendedAt != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          '點名完成：${DateFormatters.fullDateTime(item.attendedAt!)}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: SeniorTheme.availableFg,
                          ),
                        ),
                      ],
                      if (canCancel) ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _confirmCancel(item),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: SeniorTheme.dangerFg,
                              side: const BorderSide(
                                color: SeniorTheme.dangerFg,
                                width: 2,
                              ),
                            ),
                            icon: const Icon(Icons.cancel_outlined, size: 24),
                            label: const Text('取消報名'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ScheduleTabButton extends StatelessWidget {
  const _ScheduleTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? SeniorTheme.primary : SeniorTheme.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? SeniorTheme.primary : SeniorTheme.cardBorder,
            width: 1.6,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: selected ? Colors.white : SeniorTheme.ink,
          ),
        ),
      ),
    );
  }
}
