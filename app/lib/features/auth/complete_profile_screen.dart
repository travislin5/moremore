import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/auth/privacy_consent_widgets.dart';

/// Shown once after Google / LINE Sign-In when any required contact detail
/// (First/Last Name, Email, Phone Number, or PDPA consent) is still missing.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({
    required this.auth,
    super.key,
  });

  final AuthController auth;

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  late final TextEditingController _lastNameCtrl;
  late final TextEditingController _firstNameCtrl;
  final _emailCtrl = TextEditingController();
  late final TextEditingController _phoneCtrl;

  bool _loading = false;
  bool _privacyAccepted = false;
  String? _error;

  bool get _hasVerifiedEmail =>
      (widget.auth.user?.email.trim().isNotEmpty ?? false);

  @override
  void initState() {
    super.initState();
    final user = widget.auth.user;
    final savedLast = user?.lastName?.trim() ?? '';
    final savedFirst = user?.firstName?.trim() ?? '';
    if (savedLast.isNotEmpty || savedFirst.isNotEmpty) {
      _lastNameCtrl = TextEditingController(text: savedLast);
      _firstNameCtrl = TextEditingController(text: savedFirst);
    } else {
      final (lastName, firstName) = _splitDisplayName(user?.displayName ?? '');
      _lastNameCtrl = TextEditingController(text: lastName);
      _firstNameCtrl = TextEditingController(text: firstName);
    }
    _phoneCtrl = TextEditingController(
      text: _formatPhoneDisplay(user?.phoneNumber ?? ''),
    );
  }

  /// Smartly pre-fills Last Name + First Name from Google/LINE display name:
  /// - "Drew Chan" -> ("Chan", "Drew")
  /// - "林美華" -> ("林", "美華")
  (String lastName, String firstName) _splitDisplayName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return ('', '');

    if (trimmed.contains(' ')) {
      final parts = trimmed.split(RegExp(r'\s+'));
      if (parts.length >= 2) {
        return (parts.last, parts.sublist(0, parts.length - 1).join(' '));
      }
    }

    final hasCjk = RegExp(r'[\u4E00-\u9FFF]').hasMatch(trimmed);
    if (hasCjk && trimmed.length >= 2) {
      return (trimmed.substring(0, 1), trimmed.substring(1));
    }

    return ('', trimmed);
  }

  @override
  void dispose() {
    _lastNameCtrl.dispose();
    _firstNameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  String _formatPhoneDisplay(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10 && digits.startsWith('09')) {
      return '${digits.substring(0, 4)}-${digits.substring(4, 7)}-${digits.substring(7)}';
    }
    return phone;
  }

  Future<void> _handleSaveProfile() async {
    final lastName = _lastNameCtrl.text.trim();
    final firstName = _firstNameCtrl.text.trim();
    final enteredEmail = _emailCtrl.text.trim();
    final rawPhone = _phoneCtrl.text.trim();

    if (lastName.isEmpty || firstName.isEmpty) {
      setState(() => _error = '請填寫您的姓氏與名字，方便課程老師稱呼您。');
      return;
    }
    if (!_hasVerifiedEmail) {
      if (enteredEmail.isEmpty ||
          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(enteredEmail)) {
        setState(() => _error = '請填寫正確的電子信箱（例如 name@gmail.com）。');
        return;
      }
    }
    if (rawPhone.isEmpty) {
      setState(() => _error = '請填寫您的手機號碼（例如 0912-345-678）。');
      return;
    }
    if (!_privacyAccepted) {
      setState(() => _error = '請先詳閱並勾選同意《個人資料蒐集告知暨隱私權聲明》。');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.auth.completeProfile(
        phoneNumber: rawPhone,
        firstName: firstName,
        lastName: lastName,
        email: _hasVerifiedEmail ? null : enteredEmail,
        privacyAccepted: _privacyAccepted,
        privacyPolicyVersion: kPrivacyPolicyVersion,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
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
    final textTheme = Theme.of(context).textTheme;
    final email = widget.auth.user?.email ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('完善聯絡資料'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 28),
          tooltip: '稍後再填',
          onPressed: _loading ? null : () => Navigator.of(context).pop(false),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.contact_phone_rounded,
                        size: 52,
                        color: SeniorTheme.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '最後一步！填寫聯絡資料',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: SeniorTheme.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          '為方便未來通知上課時間與異動，請確認您的聯絡資料（只需填寫一次）。',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: SeniorTheme.primaryDark,
                            height: 1.4,
                          ),
                        ),
                      ),
                      if (email.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                size: 20,
                                color: Color(0xFF2E7D5B),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '已驗證信箱：$email',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: SeniorTheme.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      if (_error != null) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: SeniorTheme.dangerBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              fontSize: 17,
                              color: SeniorTheme.dangerFg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _lastNameCtrl,
                              enabled: !_loading,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.familyName],
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: const InputDecoration(
                                labelText: '姓氏 *',
                                hintText: '例如：林',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _firstNameCtrl,
                              enabled: !_loading,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.givenName],
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: const InputDecoration(
                                labelText: '名字 *',
                                hintText: '例如：美華',
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!_hasVerifiedEmail) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _emailCtrl,
                          enabled: !_loading,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: const InputDecoration(
                            labelText: '電子信箱 *',
                            hintText: '例如：name@gmail.com',
                            prefixIcon: Icon(Icons.email_outlined, size: 22),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextField(
                        controller: _phoneCtrl,
                        enabled: !_loading,
                        keyboardType: TextInputType.phone,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                        ),
                        decoration: const InputDecoration(
                          labelText: '手機號碼 *',
                          hintText: '0912-345-678',
                          prefixIcon:
                              Icon(Icons.phone_android_rounded, size: 22),
                        ),
                        onSubmitted: (_) => _handleSaveProfile(),
                      ),
                      const SizedBox(height: 18),
                      PrivacyConsentBox(
                        accepted: _privacyAccepted,
                        enabled: !_loading,
                        onChanged: (val) {
                          setState(() {
                            _privacyAccepted = val;
                            if (val &&
                                (_error?.contains('個人資料蒐集告知') ?? false)) {
                              _error = null;
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 56,
                        child: ElevatedButton.icon(
                          onPressed: _loading ? null : _handleSaveProfile,
                          icon:
                              const Icon(Icons.check_circle_rounded, size: 24),
                          label: const Text('完成並開始使用'),
                        ),
                      ),
                      if (_loading) ...[
                        const SizedBox(height: 14),
                        const Center(child: CircularProgressIndicator()),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
