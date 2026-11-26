import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/auth/privacy_consent_widgets.dart';

/// Dedicated senior-friendly Create Account page when a phone number is not
/// yet registered. Requires Last Name, First Name, Email, and SMS OTP verified
/// phone number.
class RegisterPhoneScreen extends StatefulWidget {
  const RegisterPhoneScreen({
    required this.auth,
    required this.initialPhone,
    super.key,
  });

  final AuthController auth;
  final String initialPhone;

  @override
  State<RegisterPhoneScreen> createState() => _RegisterPhoneScreenState();
}

class _RegisterPhoneScreenState extends State<RegisterPhoneScreen> {
  late final TextEditingController _phoneCtrl;
  final _lastNameCtrl = TextEditingController();
  final _firstNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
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

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(
      text: _formatPhoneDisplay(widget.initialPhone),
    );
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _phoneCtrl.dispose();
    _lastNameCtrl.dispose();
    _firstNameCtrl.dispose();
    _emailCtrl.dispose();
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
      final check = await widget.auth.checkPhoneRegistered(rawPhone);
      if (!mounted) return;
      if (check.exists) {
        setState(() {
          _error = '此手機號碼已經註冊過，請返回登入頁直接登入。';
        });
        return;
      }

      final res = await widget.auth.requestPhoneOtp(check.phoneNumber);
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

  Future<void> _handleCreateAccount() async {
    final lastName = _lastNameCtrl.text.trim();
    final firstName = _firstNameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final code = _otpCtrl.text.trim();

    if (lastName.isEmpty || firstName.isEmpty) {
      setState(() => _error = '請填寫您的姓氏與名字。');
      return;
    }
    if (email.isEmpty || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = '請填寫正確的電子信箱（例如 name@gmail.com）。');
      return;
    }
    if (!_otpSent || _verifiedPhoneTarget.isEmpty) {
      setState(() => _error = '請先點擊「發送簡訊驗證碼」以驗證手機號碼。');
      return;
    }
    if (code.length != 6) {
      setState(() => _error = '請輸入 6 位數字簡訊驗證碼。');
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
      await widget.auth.verifyPhoneOtp(
        phoneNumber: _verifiedPhoneTarget,
        code: code,
        firstName: firstName,
        lastName: lastName,
        email: email,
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
    final busy = _loading || _sendingOtp;

    return Scaffold(
      appBar: AppBar(
        title: const Text('建立新帳號'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 28),
          tooltip: '返回登入',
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
                        Icons.person_add_alt_1_rounded,
                        size: 54,
                        color: SeniorTheme.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '歡迎加入樂齡學堂',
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
                          '此手機號碼尚未註冊，請填寫以下資料並完成簡訊驗證，即可立即報名課程。',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: SeniorTheme.primaryDark,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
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
                        const SizedBox(height: 18),
                      ],
                      // Last Name + First Name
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
                      const SizedBox(height: 14),
                      // Email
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
                      const SizedBox(height: 14),
                      // Phone Number + Send OTP button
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
                          prefixIcon: Icon(Icons.phone_android_rounded, size: 22),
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
                      if (_otpSent) ...[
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
                          onSubmitted: (_) => _handleCreateAccount(),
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
                          onPressed: (busy || !_otpSent)
                              ? null
                              : _handleCreateAccount,
                          icon: const Icon(Icons.check_circle_rounded, size: 24),
                          label: const Text('完成註冊並登入'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        onPressed:
                            busy ? null : () => Navigator.of(context).pop(false),
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text(
                          '返回登入頁',
                          style: TextStyle(fontSize: 17),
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
