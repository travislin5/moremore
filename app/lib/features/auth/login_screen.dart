import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/auth/google_sign_in_service.dart';
import 'package:senior_course_app/core/config/app_config.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/auth/google_button.dart';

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

  Future<void> _handleGoogleIdToken(String idToken) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.auth.googleLogin(idToken);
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
      appBar: widget.isModal
          ? AppBar(
              title: const Text('登入帳號'),
              leading: IconButton(
                icon: const Icon(Icons.close_rounded, size: 30),
                onPressed: () => Navigator.of(context).pop(false),
              ),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        widget.adminOnly
                            ? Icons.admin_panel_settings_rounded
                            : Icons.school_rounded,
                        size: 64,
                        color: SeniorTheme.primary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        widget.adminOnly ? '樂齡學堂 管理後台' : '樂齡學堂',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.promptMessage ??
                            (widget.adminOnly
                                ? '請使用授權的管理員 Google 帳號登入'
                                : '使用 Google 帳號快速登入或註冊，即可報名課程'),
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 28),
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
                        const SizedBox(height: 20),
                      ],
                      if (_googleReady)
                        GoogleSignInButton(
                          disabled: _loading,
                          onMobilePressed: _handleMobileGoogleTap,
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
                        const SizedBox(height: 24),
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
                        const SizedBox(height: 16),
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
                      if (widget.adminOnly) ...[
                        const SizedBox(height: 14),
                        TextButton.icon(
                          onPressed: _loading
                              ? null
                              : () => Navigator.of(context)
                                  .pushReplacementNamed('/'),
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const Text(
                            '返回公開課程頁面',
                            style: TextStyle(fontSize: 17),
                          ),
                        ),
                      ],
                      if (_loading) ...[
                        const SizedBox(height: 20),
                        const Center(child: CircularProgressIndicator()),
                      ],
                      const SizedBox(height: 20),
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
