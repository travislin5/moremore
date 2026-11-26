import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/auth/google_sign_in_service.dart';
import 'package:senior_course_app/core/config/app_config.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/auth/complete_profile_screen.dart';
import 'package:senior_course_app/features/auth/google_button.dart';
import 'package:senior_course_app/features/auth/line_button.dart';
import 'package:senior_course_app/features/auth/privacy_consent_widgets.dart';
import 'package:senior_course_app/features/auth/register_phone_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    required this.auth,
    this.isModal = false,
    this.adminOnly = false,
    this.promptMessage,
    super.key,
  });

  final AuthController auth;
  final bool isModal;
  final bool adminOnly;
  final String? promptMessage;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _loading = false;
  bool _googleReady = false;
  String? _googleInitError;
  String? _error;

  // Returning-user Phone OTP state
  bool _otpSent = false;
  String _sentPhone = '';
  String? _devOtpCode;
  int _resendSeconds = 0;
  Timer? _cooldownTimer;

  StreamSubscription<String>? _tokenSub;
  StreamSubscription<String>? _errorSub;

  @override
  void initState() {
    super.initState();
    _initGoogleSignIn();
  }

  Future<void> _initGoogleSignIn() async {
    final google = GoogleSignInService.instance;
    _tokenSub = google.idTokens.listen(_handleGoogleIdToken);
    _errorSub = google.errors.listen((msg) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = msg;
        });
      }
    });

    try {
      await google.ensureInitialized();
      if (mounted) {
        setState(() => _googleReady = true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _googleReady = false;
          _googleInitError =
              'Google 登入尚未設定完成（請確認已填入 GOOGLE_CLIENT_ID）。';
        });
      }
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _tokenSub?.cancel();
    _errorSub?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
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

  void _completeIfModal() {
    if (widget.isModal && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  void _handleBackToHome() {
    if (widget.isModal) {
      Navigator.of(context).pop(false);
    } else {
      Navigator.of(context).pushReplacementNamed('/');
    }
  }

  /// Step 1: Check whether phone is already registered.
  /// - If registered: immediately send SMS OTP for login.
  /// - If not registered: guide user to the dedicated Create Account page.
  Future<void> _handlePhoneContinue() async {
    final rawPhone = _phoneCtrl.text.trim();
    if (rawPhone.isEmpty) {
      setState(() => _error = '請輸入您的手機號碼（例如 0912-345-678）。');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final check = await widget.auth.checkPhoneRegistered(rawPhone);
      if (!mounted) return;

      if (!check.exists) {
        setState(() => _loading = false);
        final created = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => RegisterPhoneScreen(
              auth: widget.auth,
              initialPhone: check.phoneNumber,
            ),
          ),
        );
        if (created == true && mounted) {
          _completeIfModal();
        }
        return;
      }

      // Already registered -> send OTP for login
      final otpRes = await widget.auth.requestPhoneOtp(check.phoneNumber);
      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _sentPhone = otpRes.phoneNumber;
        _devOtpCode = otpRes.devCode;
        _otpCtrl.clear();
      });
      _startCooldown(otpRes.resendCooldownSeconds);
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

  Future<void> _handleResendOtp() async {
    if (_sentPhone.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.auth.requestPhoneOtp(_sentPhone);
      if (!mounted) return;
      setState(() {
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
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _handleVerifyLoginOtp() async {
    final code = _otpCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _error = '請輸入 6 位數字簡訊驗證碼。');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.auth.verifyPhoneOtp(
        phoneNumber: _sentPhone,
        code: code,
      );
      if (!widget.adminOnly &&
          (widget.auth.user?.needsProfileCompletion ?? false) &&
          mounted) {
        setState(() => _loading = false);
        await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => CompleteProfileScreen(auth: widget.auth),
          ),
        );
      }
      _completeIfModal();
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

  void _resetPhoneStep() {
    _cooldownTimer?.cancel();
    setState(() {
      _otpSent = false;
      _sentPhone = '';
      _devOtpCode = null;
      _resendSeconds = 0;
      _error = null;
      _otpCtrl.clear();
    });
  }

  Future<void> _handleGoogleIdToken(String idToken) {
    return _completeGoogleLogin(idToken: idToken);
  }

  Future<void> _handleGoogleAccessToken(String accessToken) {
    return _completeGoogleLogin(accessToken: accessToken);
  }

  void _handleGoogleWebError(String error) {
    if (!mounted) return;
    if (error == 'popup_closed' || error == 'cancelled') {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = false;
      _error = error == 'popup_failed_to_open'
          ? '瀏覽器封鎖了 Google 登入視窗，請允許彈出式視窗後再試一次。'
          : 'Google 登入失敗：$error';
    });
  }

  Future<void> _completeGoogleLogin({
    String? idToken,
    String? accessToken,
  }) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.auth.googleLogin(
        idToken: idToken,
        accessToken: accessToken,
      );
      if (widget.adminOnly && !(widget.auth.user?.isVendorAdmin ?? false)) {
        final email = widget.auth.user?.email ?? '';
        await widget.auth.logout();
        if (mounted) {
          setState(() {
            _error =
                '此 Google 帳號（$email）尚未開通管理員權限。\n請將該 Email 加入 backend/.env 的 ADMIN_EMAILS 後重啟後端。';
          });
        }
        return;
      }

      // Google OAuth gives us name + email, never phone number. Guide new
      // non-admin learners through a 1-time contact details & phone OTP step.
      if (!widget.adminOnly &&
          (widget.auth.user?.needsProfileCompletion ?? false) &&
          mounted) {
        setState(() => _loading = false);
        await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => CompleteProfileScreen(auth: widget.auth),
          ),
        );
      }

      _completeIfModal();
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

  Future<void> _handleLineAuthCode(String code, String redirectUri) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.auth.lineLogin(
        code: code,
        redirectUri: redirectUri,
      );
      if (!widget.adminOnly &&
          (widget.auth.user?.needsProfileCompletion ?? false) &&
          mounted) {
        setState(() => _loading = false);
        await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => CompleteProfileScreen(auth: widget.auth),
          ),
        );
      }
      _completeIfModal();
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

  void _handleLineWebError(String error) {
    if (!mounted) return;
    if (error == 'popup_closed' || error == 'cancelled') {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = false;
      _error = error == 'popup_failed_to_open'
          ? '瀏覽器封鎖了 LINE 登入視窗，請允許彈出式視窗後再試一次。'
          : 'LINE 登入失敗：$error';
    });
  }

  Future<void> _handleMobileGoogleTap() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await GoogleSignInService.instance.authenticate();
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Google 登入已取消或發生錯誤：$e';
        });
      }
    }
  }

  Future<void> _handleDevLogin(String role) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.auth.devLogin(role: role);
      _completeIfModal();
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

  String _formatPhoneDisplay(String phone) {
    if (phone.length == 10 && phone.startsWith('09')) {
      return '${phone.substring(0, 4)}-${phone.substring(4, 7)}-${phone.substring(7)}';
    }
    return phone;
  }

  Widget _buildPhoneOtpSection() {
    if (!_otpSent) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _phoneCtrl,
            enabled: !_loading,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
            decoration: const InputDecoration(
              labelText: '手機號碼',
              hintText: '例如：0912-345-678',
              prefixIcon: Icon(Icons.phone_android_rounded, size: 24),
            ),
            onSubmitted: (_) => _handlePhoneContinue(),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _loading ? null : _handlePhoneContinue,
              icon: const Icon(Icons.arrow_forward_rounded, size: 24),
              label: const Text('使用手機號碼繼續'),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: SeniorTheme.primarySoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: SeniorTheme.primary.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.mark_email_read_rounded,
                size: 22,
                color: SeniorTheme.primaryDark,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '歡迎回來！驗證碼已寄送至\n${_formatPhoneDisplay(_sentPhone)}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: SeniorTheme.primaryDark,
                    height: 1.35,
                  ),
                ),
              ),
              TextButton(
                onPressed: _loading ? null : _resetPhoneStep,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 36),
                ),
                child: const Text(
                  '更換',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        if (_devOtpCode != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: SeniorTheme.warningBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: SeniorTheme.warningFg.withValues(alpha: 0.35),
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
                  onPressed: _loading
                      ? null
                      : () => _otpCtrl.text = _devOtpCode!,
                  child: const Text(
                    '一鍵填入',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _otpCtrl,
          enabled: !_loading,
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
            labelText: '請輸入 6 碼簡訊驗證碼',
            hintText: '000000',
          ),
          onSubmitted: (_) => _handleVerifyLoginOtp(),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 56,
          child: ElevatedButton.icon(
            onPressed: _loading ? null : _handleVerifyLoginOtp,
            icon: const Icon(Icons.check_circle_rounded, size: 24),
            label: const Text('確認登入'),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: (_loading || _resendSeconds > 0) ? null : _handleResendOtp,
          child: Text(
            _resendSeconds > 0
                ? '$_resendSeconds 秒後可重新寄送驗證碼'
                : '沒收到簡訊？重新寄送驗證碼',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('登入帳號'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 28),
          tooltip: '返回首頁',
          onPressed: _loading ? null : _handleBackToHome,
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.school_rounded,
                        size: 56,
                        color: SeniorTheme.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '樂齡學堂',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.promptMessage ??
                            (widget.adminOnly
                                ? '請使用授權的管理員 Google 帳號登入後台'
                                : '使用手機號碼、LINE 或 Google 快速登入報名課程'),
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 24),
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
                      if (!widget.adminOnly) ...[
                        _buildPhoneOtpSection(),
                        const SizedBox(height: 22),
                        const Row(
                          children: [
                            Expanded(child: Divider()),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                '或使用社群帳號快速登入',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: SeniorTheme.inkSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 16),
                        LineSignInButton(
                          disabled: _loading,
                          onWebAuthCode: _handleLineAuthCode,
                          onWebError: _handleLineWebError,
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_googleReady)
                        GoogleSignInButton(
                          disabled: _loading,
                          onMobilePressed: _handleMobileGoogleTap,
                          onWebAccessToken: _handleGoogleAccessToken,
                          onWebError: _handleGoogleWebError,
                        )
                      else if (_googleInitError != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: SeniorTheme.enrolledBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _googleInitError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              color: SeniorTheme.enrolledFg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                      if (kDebugMode) ...[
                        const SizedBox(height: 22),
                        const Row(
                          children: [
                            Expanded(child: Divider()),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                '本機開發快速測試',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: SeniorTheme.inkSecondary,
                                ),
                              ),
                            ),
                            Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: _loading
                              ? null
                              : () => _handleDevLogin(
                                    widget.adminOnly ? 'vendor_admin' : 'user',
                                  ),
                          icon: const Icon(Icons.bolt_rounded, size: 26),
                          label: Text(
                            widget.adminOnly ? '管理員一鍵開發登入' : '長輩學員一鍵開發登入',
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      if (!widget.adminOnly)
                        TextButton.icon(
                          onPressed: _loading
                              ? null
                              : () => showPrivacyPolicyDialog(context),
                          icon: const Icon(
                            Icons.privacy_tip_outlined,
                            size: 19,
                          ),
                          label: const Text(
                            '閱讀《個人資料蒐集告知暨隱私權聲明》',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      TextButton.icon(
                        onPressed: _loading ? null : _handleBackToHome,
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text(
                          '返回首頁',
                          style: TextStyle(fontSize: 17),
                        ),
                      ),
                      if (_loading) ...[
                        const SizedBox(height: 16),
                        const Center(child: CircularProgressIndicator()),
                      ],
                      const SizedBox(height: 16),
                      Text(
                        '伺服器：${AppConfig.apiBaseUrl}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          color: SeniorTheme.inkSecondary,
                        ),
                      ),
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
