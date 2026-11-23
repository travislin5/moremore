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
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SeniorScheduleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _load();
    }
  }

  Future<void> _load() async {
    if (!widget.auth.isAuthenticated) {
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
      if (mounted) {
        setState(() => _items = list);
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

  Future<void> _confirmCancel(UserEnrollment item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '確定要取消報名嗎？',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        content: Text(
          '取消「${item.course.title}」後，名額會釋出給其他長輩喔。',
          style: const TextStyle(fontSize: 19, height: 1.5),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('保留課程'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: SeniorTheme.dangerFg,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('確定取消'),
          ),
        ],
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
            content: Text('已取消報名。', style: TextStyle(fontSize: 18)),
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
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.person_pin_circle_rounded,
                size: 72,
                color: SeniorTheme.primary,
              ),
              const SizedBox(height: 16),
              const Text(
                '登入後即可查看您報名的課程',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: SeniorTheme.ink,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '您也可以先到「探索課程」免費瀏覽所有社區課程喔！',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 19, height: 1.5),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: widget.onRequestLogin,
                  icon: const Icon(Icons.login_rounded, size: 28),
                  label: const Text('前往登入'),
                ),
              ),
            ],
          ),
        ),
      );
    }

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
              Text(_error!, style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _load,
                child: const Text('重新載入'),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(32),
          children: const [
            SizedBox(height: 60),
            Icon(Icons.event_note_rounded,
                size: 64, color: SeniorTheme.inkSecondary),
            SizedBox(height: 16),
            Text(
              '您目前還沒有報名任何課程。\n請點選下方「探索課程」挑選喜歡的課吧！',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, height: 1.5),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
        itemBuilder: (context, index) {
          final item = _items[index];
          final course = item.course;

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (course.isCancelled)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: SeniorTheme.dangerBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              color: SeniorTheme.dangerFg),
                          SizedBox(width: 8),
                          Text(
                            '通知：主辦單位已取消此課程',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: SeniorTheme.dangerFg,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: SeniorTheme.availableBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_rounded,
                              size: 20, color: SeniorTheme.availableFg),
                          SizedBox(width: 6),
                          Text(
                            '已確認報名',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: SeniorTheme.availableFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Text(
                    course.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '時間：${DateFormatters.courseSchedule(course.startTime, course.endTime)}',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '講師：${course.instructorName}',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${course.isOnline ? "線上連結" : "上課地點"}：${course.locationOrLink}',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _confirmCancel(item),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SeniorTheme.dangerFg,
                        side: const BorderSide(
                          color: SeniorTheme.dangerFg,
                          width: 1.6,
                        ),
                      ),
                      icon: const Icon(Icons.cancel_outlined, size: 24),
                      label: const Text('取消報名'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
