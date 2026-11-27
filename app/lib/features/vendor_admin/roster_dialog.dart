import 'package:flutter/material.dart';
import 'package:senior_course_app/core/api/api_client.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/models/course.dart';
import 'package:senior_course_app/models/enrollment.dart';

class RosterDialog extends StatefulWidget {
  const RosterDialog({
    required this.api,
    required this.course,
    super.key,
  });

  final ApiClient api;
  final Course course;

  @override
  State<RosterDialog> createState() => _RosterDialogState();
}

class _RosterDialogState extends State<RosterDialog> {
  CourseRoster? _roster;
  String _viewMode = 'all'; // all | confirmed | cancelled | events
  bool _loading = true;
  String? _updatingEnrollmentId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.api.fetchCourseRoster(widget.course.id);
      if (mounted) {
        setState(() => _roster = data);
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

  Future<void> _setAttendance(RosterEntry entry, String targetStatus) async {
    // Tapping the already-selected button resets back to pending.
    final nextStatus =
        entry.attendanceStatus == targetStatus ? 'pending' : targetStatus;

    setState(() => _updatingEnrollmentId = entry.enrollmentId);
    try {
      await widget.api.updateAttendance(
        courseId: widget.course.id,
        enrollmentId: entry.enrollmentId,
        attendanceStatus: nextStatus,
      );
      await _load();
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
        setState(() => _updatingEnrollmentId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final roster = _roster;

    return AlertDialog(
      title: Text(
        '報名名單與點名：${widget.course.title}',
        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 640,
        height: 480,
        child: _loading && roster == null
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : roster == null
                    ? const SizedBox.shrink()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 14,
                            runSpacing: 8,
                            children: [
                              Text(
                                '有效報名：${roster.confirmedCount} / ${widget.course.capacity} 人',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: SeniorTheme.enrolledFg,
                                ),
                              ),
                              Text(
                                '已報到：${roster.attendedCount} 人',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: SeniorTheme.availableFg,
                                ),
                              ),
                              Text(
                                '已取消：${roster.cancelledCount} 人',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: SeniorTheme.dangerFg,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _FilterTab(
                                label: '全部 (${roster.totalCount})',
                                selected: _viewMode == 'all',
                                onTap: () => setState(() => _viewMode = 'all'),
                              ),
                              _FilterTab(
                                label: '已報名 (${roster.confirmedCount})',
                                selected: _viewMode == 'confirmed',
                                onTap: () =>
                                    setState(() => _viewMode = 'confirmed'),
                              ),
                              _FilterTab(
                                label: '已取消 (${roster.cancelledCount})',
                                selected: _viewMode == 'cancelled',
                                onTap: () =>
                                    setState(() => _viewMode = 'cancelled'),
                              ),
                              _FilterTab(
                                label: '異動紀錄 (${roster.events.length})',
                                selected: _viewMode == 'events',
                                onTap: () =>
                                    setState(() => _viewMode = 'events'),
                              ),
                            ],
                          ),
                          const Divider(height: 20),
                          Expanded(
                            child: _viewMode == 'events'
                                ? _buildEventsList(roster.events)
                                : _buildEntriesList(roster.entries),
                          ),
                        ],
                      ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('重新整理', style: TextStyle(fontSize: 16)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('關閉'),
        ),
      ],
    );
  }

  Widget _buildEntriesList(List<RosterEntry> allEntries) {
    final entries = switch (_viewMode) {
      'confirmed' => allEntries.where((e) => e.isConfirmed).toList(),
      'cancelled' => allEntries.where((e) => e.isCancelled).toList(),
      _ => List<RosterEntry>.from(allEntries),
    }
      ..sort((a, b) {
        if (a.isConfirmed != b.isConfirmed) {
          return a.isConfirmed ? -1 : 1;
        }
        return a.enrolledAt.compareTo(b.enrolledAt);
      });

    if (entries.isEmpty) {
      return const Center(
        child: Text(
          '目前這個分類沒有報名紀錄。',
          style: TextStyle(fontSize: 18, color: SeniorTheme.inkSecondary),
        ),
      );
    }

    return ListView.separated(
      itemCount: entries.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final orderNum = index + 1;
        final isCancelled = entry.isCancelled;
        final isBusy = _updatingEnrollmentId == entry.enrollmentId;

        final (badgeText, bg, fg) = isCancelled
            ? ('已取消', SeniorTheme.dangerBg, SeniorTheme.dangerFg)
            : entry.isAttended
                ? ('已完成報到', SeniorTheme.availableBg, SeniorTheme.availableFg)
                : entry.isNoShow
                    ? ('未出席', SeniorTheme.fullBg, SeniorTheme.fullFg)
                    : ('已報名', SeniorTheme.enrolledBg, SeniorTheme.enrolledFg);

        final contactLine = [
          if (entry.phoneNumber != null && entry.phoneNumber!.isNotEmpty)
            entry.phoneNumber!,
          if (entry.email.isNotEmpty) entry.email,
        ].join('  •  ');

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Clean sign-up order number (#1, #2, #3...)
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isCancelled
                      ? SeniorTheme.dangerBg
                      : SeniorTheme.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isCancelled
                        ? SeniorTheme.dangerFg.withValues(alpha: 0.35)
                        : SeniorTheme.cardBorder,
                  ),
                ),
                child: Text(
                  '$orderNum',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isCancelled
                        ? SeniorTheme.dangerFg
                        : SeniorTheme.ink,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          entry.displayName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: SeniorTheme.ink,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: fg,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (contactLine.isNotEmpty)
                      Text(
                        contactLine,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: SeniorTheme.ink,
                          height: 1.4,
                        ),
                      ),
                    Text(
                      '報名順序第 $orderNum 位・報名時間：${DateFormatters.fullDateTime(entry.enrolledAt)}'
                      '${entry.attendedAt != null ? "\n報到時間：${DateFormatters.fullDateTime(entry.attendedAt!)}" : ""}'
                      '${entry.cancelledAt != null ? "\n取消時間：${DateFormatters.fullDateTime(entry.cancelledAt!)}" : ""}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: SeniorTheme.inkSecondary,
                        height: 1.4,
                      ),
                    ),
                    if (entry.isConfirmed) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _AttendanceChip(
                            label: '點名報到',
                            active: entry.isAttended,
                            activeBg: SeniorTheme.availableBg,
                            activeFg: SeniorTheme.availableFg,
                            disabled: isBusy,
                            onTap: () => _setAttendance(entry, 'attended'),
                          ),
                          _AttendanceChip(
                            label: '標記未出席',
                            active: entry.isNoShow,
                            activeBg: SeniorTheme.fullBg,
                            activeFg: SeniorTheme.fullFg,
                            disabled: isBusy,
                            onTap: () => _setAttendance(entry, 'no_show'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEventsList(List<EnrollmentEventItem> events) {
    if (events.isEmpty) {
      return const Center(
        child: Text(
          '目前尚無異動紀錄。',
          style: TextStyle(fontSize: 18, color: SeniorTheme.inkSecondary),
        ),
      );
    }

    return ListView.separated(
      itemCount: events.length,
      separatorBuilder: (_, __) => const Divider(),
      itemBuilder: (context, index) {
        final ev = events[index];
        final (label, bg, fg) = switch (ev.action) {
          'cancelled' => ('取消報名', SeniorTheme.dangerBg, SeniorTheme.dangerFg),
          're_enrolled' => (
              '重新報名',
              SeniorTheme.warningBg,
              SeniorTheme.warningFg
            ),
          'checked_in' => (
              '點名報到',
              SeniorTheme.availableBg,
              SeniorTheme.availableFg
            ),
          'marked_no_show' => (
              '標記未出席',
              SeniorTheme.fullBg,
              SeniorTheme.fullFg
            ),
          'attendance_reset' => (
              '重設點名',
              SeniorTheme.fullBg,
              SeniorTheme.fullFg
            ),
          _ => ('完成報名', SeniorTheme.enrolledBg, SeniorTheme.enrolledFg),
        };

        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ),
              Text(
                ev.email.isNotEmpty
                    ? '${ev.displayName} (${ev.email})'
                    : ev.displayName,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          subtitle: Text(
            DateFormatters.fullDateTime(ev.createdAt),
            style: const TextStyle(fontSize: 14),
          ),
        );
      },
    );
  }
}

class _AttendanceChip extends StatelessWidget {
  const _AttendanceChip({
    required this.label,
    required this.active,
    required this.activeBg,
    required this.activeFg,
    required this.disabled,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color activeBg;
  final Color activeFg;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: active ? activeFg : SeniorTheme.inkSecondary,
        ),
      ),
      selected: active,
      showCheckmark: false,
      selectedColor: activeBg,
      backgroundColor: SeniorTheme.surface,
      side: BorderSide(
        color: active ? activeFg : SeniorTheme.cardBorder,
        width: active ? 1.8 : 1.2,
      ),
      onSelected: disabled ? null : (_) => onTap(),
    );
  }
}

class _FilterTab extends StatelessWidget {
  const _FilterTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : SeniorTheme.ink,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      selectedColor: SeniorTheme.primary,
      backgroundColor: SeniorTheme.background,
      side: BorderSide(
        color: selected ? SeniorTheme.primary : SeniorTheme.cardBorder,
        width: 1.4,
      ),
      onSelected: (_) => onTap(),
    );
  }
}
