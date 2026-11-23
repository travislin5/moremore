import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/config/app_config.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';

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
  String? _error;

  void _completeIfModal() {
    if (widget.isModal && mounted) {
      Navigator.of(context).pop(true);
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

  Future<void> _showGoogleTokenDialog() async {
    final controller = TextEditingController();
    final token = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('使用 Google 帳號登入'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '本機 MVP 模式可直接貼上 Google ID Token 測試驗證流程，或使用下方「快速體驗」一鍵登入。',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Google ID Token',
                hintText: 'eyJhbGciOi...',
              ),
              minLines: 2,
              maxLines: 4,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消', style: TextStyle(fontSize: 18)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('驗證登入'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (token == null || token.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.auth.googleLogin(token);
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
                                ? '請以管理員帳號登入以管理課程與報名名單'
                                : '登入後即可一鍵報名與查看我的課程'),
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
                              fontSize: 18,
                              color: SeniorTheme.dangerFg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                      if (widget.adminOnly) ...[
                        ElevatedButton.icon(
                          onPressed: _loading
                              ? null
                              : () => _handleDevLogin('vendor_admin'),
                          icon: const Icon(Icons.login_rounded, size: 28),
                          label: const Text('管理員一鍵登入（開發模式）'),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: _loading
                              ? null
                              : () => Navigator.of(context)
                                  .pushReplacementNamed('/'),
                          icon: const Icon(Icons.arrow_back_rounded, size: 26),
                          label: const Text('返回公開課程頁面'),
                        ),
                      ] else ...[
                        ElevatedButton.icon(
                          onPressed:
                              _loading ? null : () => _handleDevLogin('senior'),
                          icon: const Icon(Icons.login_rounded, size: 28),
                          label: const Text('長輩學員一鍵體驗登入'),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: _loading ? null : _showGoogleTokenDialog,
                          icon: const Icon(Icons.g_mobiledata_rounded, size: 32),
                          label: const Text('使用 Google 帳號登入'),
                        ),
                      ],
                      if (_loading) ...[
                        const SizedBox(height: 20),
                        const Center(child: CircularProgressIndicator()),
                      ],
                      const SizedBox(height: 24),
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
