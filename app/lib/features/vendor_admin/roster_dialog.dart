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
  List<RosterEntry> _roster = [];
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
      final list = await widget.api.fetchCourseRoster(widget.course.id);
      if (mounted) {
        setState(() => _roster = list);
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
    return AlertDialog(
      title: Text(
        '報名名單：${widget.course.title}',
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 540,
        height: 400,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : _roster.isEmpty
                    ? const Center(
                        child: Text(
                          '目前尚無長輩報名這堂課程。',
                          style: TextStyle(fontSize: 18),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '已確認報名：${_roster.length} / ${widget.course.capacity} 人',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: SeniorTheme.primaryDark,
                            ),
                          ),
                          const Divider(height: 20),
                          Expanded(
                            child: ListView.separated(
                              itemCount: _roster.length,
                              separatorBuilder: (_, __) => const Divider(),
                              itemBuilder: (context, index) {
                                final entry = _roster[index];
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    backgroundColor: SeniorTheme.availableBg,
                                    foregroundColor: SeniorTheme.availableFg,
                                    child: Text(
                                      '${index + 1}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    entry.displayName,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${entry.email}'
                                    '${entry.phoneNumber != null ? "  •  ${entry.phoneNumber}" : ""}\n'
                                    '報名時間：${DateFormatters.fullDateTime(entry.enrolledAt)}',
                                    style: const TextStyle(fontSize: 15),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
      ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('關閉'),
        ),
      ],
    );
  }
}
