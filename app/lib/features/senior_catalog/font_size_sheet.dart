import 'package:flutter/material.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';

/// Opens a visual font-size picker with a live preview card and actual-size `字` buttons.
Future<void> showFontSizeSheet(
  BuildContext context,
  FontScaleController fontScale,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: SeniorTheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _FontSizeSheetContent(fontScale: fontScale),
  );
}

class _FontSizeSheetContent extends StatelessWidget {
  const _FontSizeSheetContent({required this.fontScale});

  final FontScaleController fontScale;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: ListenableBuilder(
          listenable: fontScale,
          builder: (context, _) {
            final currentLevel = fontScale.level;
            final previewScale = fontScale.scale;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: SeniorTheme.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Keep header and picker controls at a stable readable scale
                // so buttons remain easy to tap even when previewing largest text.
                MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(1.0),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '調整字體大小',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: SeniorTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        '點選下方「字」按鈕，直接看預覽大小',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          color: SeniorTheme.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      // Live preview box that scales in real time!
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: SeniorTheme.background,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: SeniorTheme.cardBorder,
                            width: 1.4,
                          ),
                        ),
                        child: MediaQuery(
                          data: MediaQuery.of(context).copyWith(
                            textScaler: TextScaler.linear(previewScale),
                          ),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '手機攝影輕鬆學',
                                style: TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800,
                                  color: SeniorTheme.ink,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                '12/05 (六) 09:30–11:30',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w500,
                                  color: SeniorTheme.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      // 3 actual-size visual buttons: small 字 | medium 字 | large 字
                      Row(
                        children: [
                          Expanded(
                            child: _VisualSizeOption(
                              selected: currentLevel == 0,
                              sampleFontSize: 22,
                              caption: '標準',
                              onTap: () => fontScale.setLevel(0),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _VisualSizeOption(
                              selected: currentLevel == 1,
                              sampleFontSize: 30,
                              caption: '較大',
                              onTap: () => fontScale.setLevel(1),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _VisualSizeOption(
                              selected: currentLevel == 2,
                              sampleFontSize: 38,
                              caption: '最大',
                              onTap: () => fontScale.setLevel(2),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('完成'),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _VisualSizeOption extends StatelessWidget {
  const _VisualSizeOption({
    required this.selected,
    required this.sampleFontSize,
    required this.caption,
    required this.onTap,
  });

  final bool selected;
  final double sampleFontSize;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        height: 108,
        decoration: BoxDecoration(
          color: selected ? SeniorTheme.availableBg : SeniorTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? SeniorTheme.primary : SeniorTheme.cardBorder,
            width: selected ? 2.6 : 1.4,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: Center(
                child: Text(
                  '字',
                  style: TextStyle(
                    fontSize: sampleFontSize,
                    fontWeight: FontWeight.w900,
                    color: selected ? SeniorTheme.primaryDark : SeniorTheme.ink,
                    height: 1.0,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 18,
                      color: SeniorTheme.primaryDark,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    caption,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? SeniorTheme.primaryDark
                          : SeniorTheme.inkSecondary,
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
