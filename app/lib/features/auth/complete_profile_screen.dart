import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/auth/privacy_consent_widgets.dart';

/// Shown once after Google Sign-In when the user has not yet provided a
/// verified phone number (Google OAuth supplies name + email, never phone).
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
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _loading = false;
  bool _sendingOtp = false;
  bool _otpSent = false;
  bool _privacyAccepted = false;
  String _verifiedPhoneTarget = '';
  String? _devOtpCode;
  String? _error;
  int _resendSeconds = 0;
  Timer? _cooldownTimer;

  bool get _hasVerifiedEmail =>
      (widget.auth.user?.email.trim().isNotEmpty ?? false);

  bool get _hasVerifiedPhone =>
      (widget.auth.user?.phoneNumber?.trim().isNotEmpty ?? false);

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
  }

  /// Smartly pre-fills Last Name + First Name from Google's display name:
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
    _cooldownTimer?.cancel();
    _lastNameCtrl.dispose();
    _firstNameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  String _formatPhoneDisplay(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10 && digits.startsWith('09')) {
      return '${digits.substring(0, 4)}-${digits.substring(4, 7)}-${digits.substring(7)}';
    }
    return phone;
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _resendSeconds = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _handleSendOtp() async {
    final rawPhone = _phoneCtrl.text.trim();
    if (rawPhone.isEmpty) {
      setState(() => _error = '請輸入您的手機號碼（例如 0912-345-678）。');
      return;
    }

    setState(() {
      _sendingOtp = true;
      _error = null;
    });
    try {
      final res = await widget.auth.requestPhoneOtp(rawPhone);
      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _verifiedPhoneTarget = res.phoneNumber;
        _devOtpCode = res.devCode;
        _otpCtrl.clear();
      });
      _startCooldown(res.resendCooldownSeconds);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _sendingOtp = false);
      }
    }
  }

  Future<void> _handleSaveProfile() async {
    final lastName = _lastNameCtrl.text.trim();
    final firstName = _firstNameCtrl.text.trim();
    final enteredEmail = _emailCtrl.text.trim();
    final code = _otpCtrl.text.trim();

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
    if (!_hasVerifiedPhone) {
      if (!_otpSent || _verifiedPhoneTarget.isEmpty) {
        setState(() => _error = '請先點擊「發送簡訊驗證碼」以驗證您的手機號碼。');
        return;
      }
      if (code.length != 6) {
        setState(() => _error = '請輸入 6 位數字簡訊驗證碼。');
        return;
      }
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
        phoneNumber: _hasVerifiedPhone
            ? (widget.auth.user?.phoneNumber ?? '')
            : _verifiedPhoneTarget,
        code: _hasVerifiedPhone ? '' : code,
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
    final busy = _loading || _sendingOtp;

    return Scaffold(
      appBar: AppBar(
        title: const Text('完善聯絡資料'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 28),
          tooltip: '稍後再填',
          onPressed: busy ? null : () => Navigator.of(context).pop(false),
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
                          '為方便未來通知上課時間與異動，請確認您的姓名並驗證手機號碼（只需填寫一次）。',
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
                              enabled: !busy,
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
                              enabled: !busy,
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
                          enabled: !busy,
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
                      if (_hasVerifiedPhone)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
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
                                  '已驗證手機：${_formatPhoneDisplay(widget.auth.user?.phoneNumber ?? '')}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: SeniorTheme.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        TextField(
                          controller: _phoneCtrl,
                          enabled: !busy,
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
                          onChanged: (_) {
                            if (_otpSent) {
                              setState(() {
                                _otpSent = false;
                                _verifiedPhoneTarget = '';
                                _devOtpCode = null;
                                _otpCtrl.clear();
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed: (busy || _resendSeconds > 0)
                                ? null
                                : _handleSendOtp,
                            icon: const Icon(Icons.sms_rounded, size: 22),
                            label: Text(
                              _sendingOtp
                                  ? '發送中...'
                                  : _resendSeconds > 0
                                      ? '$_resendSeconds 秒後可重新發送驗證碼'
                                      : (_otpSent ? '重新發送簡訊驗證碼' : '發送簡訊驗證碼'),
                            ),
                          ),
                        ),
                      ],
                      if (!_hasVerifiedPhone && _otpSent) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: SeniorTheme.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '已發送 6 碼驗證碼至 ${_formatPhoneDisplay(_verifiedPhoneTarget)}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: SeniorTheme.primaryDark,
                            ),
                          ),
                        ),
                        if (_devOtpCode != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: SeniorTheme.warningBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: SeniorTheme.warningFg
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '開發測試驗證碼：$_devOtpCode\n（正式上線將以簡訊寄送）',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: SeniorTheme.warningFg,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => _otpCtrl.text = _devOtpCode!,
                                  child: const Text(
                                    '一鍵填入',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        TextField(
                          controller: _otpCtrl,
                          enabled: !busy,
                          keyboardType: TextInputType.number,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 8,
                          ),
                          decoration: const InputDecoration(
                            labelText: '請輸入 6 碼簡訊驗證碼 *',
                            hintText: '000000',
                          ),
                          onSubmitted: (_) => _handleSaveProfile(),
                        ),
                      ],
                      const SizedBox(height: 18),
                      PrivacyConsentBox(
                        accepted: _privacyAccepted,
                        enabled: !busy,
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
                          onPressed:
                              (busy || (!_hasVerifiedPhone && !_otpSent))
                                  ? null
                                  : _handleSaveProfile,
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
