import 'package:flutter/material.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';

/// Organization name shown in the Taiwan PDPA notice (easy to update later).
const String kPrivacyOrgName = '樂齡';

/// Stored in `users.privacy_policy_version` upon consent.
const String kPrivacyPolicyVersion = '2026-11-v1';

/// Displays the full Taiwan PDPA Article 8 (個人資料保護法第8條) notice
/// in large, senior-readable typography. Returns `true` if the user taps
/// 「我已詳閱並同意」.
Future<bool?> showPrivacyPolicyDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '個人資料蒐集告知暨隱私權聲明',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: SeniorTheme.ink,
            ),
          ),
          SizedBox(height: 4),
          Text(
            '版本：$kPrivacyPolicyVersion｜依據台灣《個人資料保護法》第 8 條',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: SeniorTheme.inkSecondary,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              _PolicyIntro(
                '$kPrivacyOrgName非常重視您的個人資料保護。在您註冊帳號、填寫聯絡資料或報名課程前，請詳閱以下說明：',
              ),
              _PolicySection(
                title: '一、蒐集單位名稱',
                body: '$kPrivacyOrgName（本平台營運單位）。',
              ),
              _PolicySection(
                title: '二、蒐集目的',
                body: '用於學員帳號建立與身分驗證、課程報名與名額管理、上課時間與課程異動通知、出席簽到紀錄及學員服務聯繫。',
              ),
              _PolicySection(
                title: '三、蒐集之個人資料類別',
                body: '您的姓名（姓氏、名字）、手機號碼、電子信箱，以及您於本平台之課程報名與出席紀錄。',
              ),
              _PolicySection(
                title: '四、個人資料利用之期間、地區、對象及方式',
                body: '• 期間：自您註冊起至您要求刪除帳號或本平台停止服務為止（法令另有保存規定者依其規定）。\n'
                    '• 地區：台灣地區及本平台所使用之安全雲端伺服器所在地。\n'
                    '• 對象：限於$kPrivacyOrgName營運人員、授課講師（僅限開課名冊聯繫所需），以及依合作必要性提供簡訊驗證或系統維運之受託廠商。\n'
                    '• 方式：以電子紀錄、簡訊通知、電話或電子郵件等符合安全保護措施之方式處理與利用。',
              ),
              _PolicySection(
                title: '五、您依法享有之權利（個資法第 3 條）',
                body: '您隨時可向$kPrivacyOrgName行使以下權利：\n'
                    '1. 查詢或請求閱覽您的個人資料。\n'
                    '2. 請求製給複製本。\n'
                    '3. 請求補充或更正資料。\n'
                    '4. 請求停止蒐集、處理或利用。\n'
                    '5. 請求刪除您的帳號與個人資料。\n'
                    '如需行使上述權利，請隨時聯繫$kPrivacyOrgName客服人員，我們將儘速為您處理。',
              ),
              _PolicySection(
                title: '六、不提供個人資料之權益影響',
                body: '您可以自由選擇是否提供上述個人資料；惟若不提供或提供不完整，將無法完成簡訊驗證、帳號註冊、課程報名及接收上課異動通知。',
              ),
            ],
          ),
        ),
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  icon: const Icon(Icons.check_circle_rounded, size: 22),
                  label: const Text('我已詳閱並同意'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('關閉'),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PolicyIntro extends StatelessWidget {
  const _PolicyIntro(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 17,
          height: 1.5,
          color: SeniorTheme.ink,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _PolicySection extends StatelessWidget {
  const _PolicySection({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: SeniorTheme.primaryDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              fontSize: 16,
              height: 1.5,
              color: SeniorTheme.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Large, senior-friendly unchecked-by-default PDPA consent box.
class PrivacyConsentBox extends StatelessWidget {
  const PrivacyConsentBox({
    required this.accepted,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  final bool accepted;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  Future<void> _openPolicy(BuildContext context) async {
    final agreed = await showPrivacyPolicyDialog(context);
    if (agreed == true && enabled) {
      onChanged(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
      decoration: BoxDecoration(
        color: accepted ? SeniorTheme.primarySoft : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accepted ? SeniorTheme.primary : SeniorTheme.cardBorder,
          width: accepted ? 1.6 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: enabled ? () => onChanged(!accepted) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Transform.scale(
                    scale: 1.2,
                    child: Checkbox(
                      value: accepted,
                      onChanged: enabled
                          ? (val) => onChanged(val ?? false)
                          : null,
                      activeColor: SeniorTheme.primary,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        '我已詳閱並同意$kPrivacyOrgName之《個人資料蒐集告知暨隱私權聲明》',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: SeniorTheme.ink,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 42),
            child: TextButton.icon(
              onPressed: enabled ? () => _openPolicy(context) : null,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                minimumSize: const Size(0, 38),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.description_outlined, size: 19),
              label: const Text(
                '點此閱讀完整個資聲明內容',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
