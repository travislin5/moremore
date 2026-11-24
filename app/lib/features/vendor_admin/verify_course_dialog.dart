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
  String _decision = 'approved'; // approved | needs_revision | rejected
  late final TextEditingController _notesCtrl;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _notesCtrl = TextEditingController(text: widget.course.reviewNotes ?? '');
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  bool get _notesRequired =>
      _decision == 'needs_revision' || _decision == 'rejected';

  Future<void> _submitReview() async {
    final notes = _notesCtrl.text.trim();
    if (_notesRequired && notes.isEmpty) {
      setState(() {
        _error = _decision == 'needs_revision'
            ? '請填寫需要修改的項目與說明。'
            : '請填寫退件拒絕的原因。';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.api.reviewCourse(
        widget.course.id,
        decision: _decision,
        notes: notes,
      );
      if (mounted) {
        Navigator.of(context).pop(_decision);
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

    final (buttonLabel, buttonColor, buttonIcon) = switch (_decision) {
      'needs_revision' => (
          '退回並要求修改',
          SeniorTheme.warningFg,
          Icons.edit_note_rounded,
        ),
      'rejected' => (
          '確定退件拒絕',
          SeniorTheme.dangerFg,
          Icons.block_rounded,
        ),
      _ => (
          '審核通過並公開發布',
          SeniorTheme.primary,
          Icons.check_circle_outline_rounded,
        ),
    };

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.fact_check_outlined, color: SeniorTheme.primary, size: 28),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              '審核課程',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 580,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SeniorTheme.dangerBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: SeniorTheme.dangerFg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (c.coverImageUrl != null && c.coverImageUrl!.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 150,
                    child: Image.network(
                      c.coverImageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Text(
                c.title,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: SeniorTheme.ink,
                ),
              ),
              const SizedBox(height: 10),
              _PreviewRow(label: '課程分類', value: c.category),
              _PreviewRow(
                label: '上課類型',
                value: c.isRecurring ? '期課（共 ${c.totalSessions} 堂）' : '單次課程',
              ),
              _PreviewRow(label: '授課講師', value: c.instructorName),
              _PreviewRow(
                label: '上課時間',
                value: c.isRecurring
                    ? '${DateFormatters.primaryCourseSchedule(c)}\n${DateFormatters.recurringRangeLine(c) ?? ""}'
                    : DateFormatters.courseSchedule(c.startTime, c.endTime),
              ),
              _PreviewRow(
                label: c.isOnline ? '線上連結' : '上課地點',
                value: c.locationOrLink,
              ),
              _PreviewRow(label: '名額上限', value: '${c.capacity} 人'),
              _PreviewRow(
                label: '課程費用',
                value: c.isFree ? '免費' : '${c.priceLabel}（現場繳費）',
              ),
              const SizedBox(height: 6),
              Text(
                c.description,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.5,
                  color: SeniorTheme.inkSecondary,
                ),
              ),
              const Divider(height: 28),
              const Text(
                '請選擇審核結果',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: SeniorTheme.ink,
                ),
              ),
              const SizedBox(height: 10),
              _DecisionTile(
                selected: _decision == 'approved',
                title: '1. 審核通過並公開發布',
                subtitle: '立即顯示於用戶端「探索課程」並開放報名',
                icon: Icons.check_circle_rounded,
                activeBg: SeniorTheme.availableBg,
                activeFg: SeniorTheme.availableFg,
                onTap: () => setState(() {
                  _decision = 'approved';
                  _error = null;
                }),
              ),
              const SizedBox(height: 8),
              _DecisionTile(
                selected: _decision == 'needs_revision',
                title: '2. 需修改後重送',
                subtitle: '暫不公開，請在下方填寫需修改的內容說明',
                icon: Icons.edit_note_rounded,
                activeBg: SeniorTheme.warningBg,
                activeFg: SeniorTheme.warningFg,
                onTap: () => setState(() {
                  _decision = 'needs_revision';
                  _error = null;
                }),
              ),
              const SizedBox(height: 8),
              _DecisionTile(
                selected: _decision == 'rejected',
                title: '3. 退件拒絕上架',
                subtitle: '完全拒絕此課程，請在下方說明退件原因',
                icon: Icons.cancel_rounded,
                activeBg: SeniorTheme.dangerBg,
                activeFg: SeniorTheme.dangerFg,
                onTap: () => setState(() {
                  _decision = 'rejected';
                  _error = null;
                }),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _notesCtrl,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: switch (_decision) {
                    'needs_revision' => '修改建議說明（必填）*',
                    'rejected' => '退件原因（必填）*',
                    _ => '審核備註（選填）',
                  },
                  hintText: switch (_decision) {
                    'needs_revision' => '例如：請補充課前準備事項，並確認教室樓層編號',
                    'rejected' => '例如：課程主題重複或時間與現有活動衝突',
                    _ => '可留空，或填寫審核備註',
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('取消', style: TextStyle(fontSize: 17)),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: buttonColor),
          onPressed: _submitting ? null : _submitReview,
          icon: Icon(buttonIcon),
          label: Text(_submitting ? '送出中...' : buttonLabel),
        ),
      ],
    );
  }
}

class _DecisionTile extends StatelessWidget {
  const _DecisionTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.activeBg,
    required this.activeFg,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color activeBg;
  final Color activeFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? activeBg : SeniorTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? activeFg : SeniorTheme.border,
            width: selected ? 2 : 1.2,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 28,
              color: selected ? activeFg : SeniorTheme.inkSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: selected ? activeFg : SeniorTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 14,
                      color: selected ? activeFg : SeniorTheme.inkSecondary,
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
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 86,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: SeniorTheme.inkSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 16,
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
