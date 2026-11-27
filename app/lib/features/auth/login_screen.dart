import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/auth/google_sign_in_service.dart';
import 'package:senior_course_app/core/config/app_config.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/auth/complete_profile_screen.dart';
import 'package:senior_course_app/features/auth/google_button.dart';
import 'package:senior_course_app/features/auth/line_button.dart';
import 'package:senior_course_app/features/auth/privacy_consent_widgets.dart';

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
  bool _loading = false;
  bool _googleReady = false;
  String? _googleInitError;
  String? _error;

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
    _tokenSub?.cancel();
    _errorSub?.cancel();
    super.dispose();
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
                                : '使用 LINE 或 Google 帳號快速登入，即可報名課程'),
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
