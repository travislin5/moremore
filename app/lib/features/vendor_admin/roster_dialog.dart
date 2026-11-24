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

  @override
  Widget build(BuildContext context) {
    final roster = _roster;

    return AlertDialog(
      title: Text(
        '報名名單與紀錄：${widget.course.title}',
        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 600,
        height: 460,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : roster == null
                    ? const SizedBox.shrink()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              Text(
                                '目前有效報名：${roster.confirmedCount} / ${widget.course.capacity} 人',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: SeniorTheme.primaryDark,
                                ),
                              ),
                              Text(
                                '已取消：${roster.cancelledCount} 人',
                                style: const TextStyle(
                                  fontSize: 17,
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
      _ => allEntries,
    };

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
      separatorBuilder: (_, __) => const Divider(),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final isCancelled = entry.isCancelled;
        final bg = isCancelled ? SeniorTheme.dangerBg : SeniorTheme.availableBg;
        final fg = isCancelled ? SeniorTheme.dangerFg : SeniorTheme.availableFg;

        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: bg,
            foregroundColor: fg,
            child: Icon(
              isCancelled ? Icons.cancel_outlined : Icons.check_rounded,
            ),
          ),
          title: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                entry.displayName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isCancelled ? '已取消' : '已報名',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${entry.email}'
              '${entry.phoneNumber != null ? "  •  ${entry.phoneNumber}" : ""}\n'
              '報名時間：${DateFormatters.fullDateTime(entry.enrolledAt)}'
              '${entry.cancelledAt != null ? "\n取消時間：${DateFormatters.fullDateTime(entry.cancelledAt!)}" : ""}',
              style: const TextStyle(fontSize: 15, height: 1.4),
            ),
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
              SeniorTheme.enrolledBg,
              SeniorTheme.enrolledFg
            ),
          _ => ('完成報名', SeniorTheme.availableBg, SeniorTheme.availableFg),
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
                '${ev.displayName} (${ev.email})',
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
      selectedColor: SeniorTheme.primary,
      onSelected: (_) => onTap(),
    );
  }
}
