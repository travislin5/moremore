import 'package:flutter/material.dart';
import 'package:senior_course_app/core/api/api_client.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/models/course.dart';

class VerifyCourseDialog extends StatefulWidget {
  const VerifyCourseDialog({
    required this.api,
    required this.course,
    super.key,
  });

  final ApiClient api;
  final Course course;

  @override
  State<VerifyCourseDialog> createState() => _VerifyCourseDialogState();
}

class _VerifyCourseDialogState extends State<VerifyCourseDialog> {
  bool _submitting = false;
  String? _error;

  Future<void> _confirmVerify() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.api.verifyCourse(widget.course.id);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.course;

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.verified_outlined, color: SeniorTheme.primary, size: 28),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              '審核課程並公開發布',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SeniorTheme.availableBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  '請確認以下課程資訊無誤。審核通過後，課程將立即顯示於用戶端「探索課程」頁面並開放報名。',
                  style: TextStyle(
                    fontSize: 16,
                    color: SeniorTheme.availableFg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SeniorTheme.dangerBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: SeniorTheme.dangerFg),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (c.coverImageUrl != null && c.coverImageUrl!.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 160,
                    child: Image.network(
                      c.coverImageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Text(
                c.title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: SeniorTheme.ink,
                ),
              ),
              const SizedBox(height: 12),
              _PreviewRow(label: '課程分類', value: c.category),
              _PreviewRow(label: '授課講師', value: c.instructorName),
              _PreviewRow(
                label: '上課時間',
                value: DateFormatters.courseSchedule(c.startTime, c.endTime),
              ),
              _PreviewRow(
                label: c.isOnline ? '線上連結' : '上課地點',
                value: c.locationOrLink,
              ),
              _PreviewRow(label: '名額上限', value: '${c.capacity} 人'),
              const Divider(height: 24),
              const Text(
                '課程介紹',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: SeniorTheme.inkSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                c.description,
                style: const TextStyle(fontSize: 17, height: 1.5),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('稍後再審', style: TextStyle(fontSize: 17)),
        ),
        ElevatedButton.icon(
          onPressed: _submitting ? null : _confirmVerify,
          icon: const Icon(Icons.check_circle_outline_rounded),
          label: Text(_submitting ? '發布中...' : '確認審核通過並公開發布'),
        ),
      ],
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: SeniorTheme.inkSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: SeniorTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
