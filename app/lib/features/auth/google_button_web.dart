import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:senior_course_app/core/config/app_config.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';

@JS('startGoogleWebLogin')
external void _startGoogleWebLogin(
  JSString clientId,
  JSFunction onSuccess,
  JSFunction onError,
);

/// Pure Flutter Google Sign-In button for Web that launches Google's official
/// GIS OAuth2 popup synchronously on tap — works reliably on desktop, mobile
/// browsers, and Chrome DevTools mobile emulation without iframe click issues.
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    required this.onMobilePressed,
    this.onWebAccessToken,
    this.onWebError,
    this.disabled = false,
    super.key,
  });

  final VoidCallback onMobilePressed;
  final ValueChanged<String>? onWebAccessToken;
  final ValueChanged<String>? onWebError;
  final bool disabled;

  void _handleWebTap() {
    _startGoogleWebLogin(
      AppConfig.googleClientId.toJS,
      ((JSString token) {
        onWebAccessToken?.call(token.toDart);
      }).toJS,
      ((JSString err) {
        onWebError?.call(err.toDart);
      }).toJS,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: OutlinedButton(
        onPressed: disabled ? null : _handleWebTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: SeniorTheme.ink,
          side: const BorderSide(color: Color(0xFFDADCE0), width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'G',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF4285F4),
                  height: 1.0,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Flexible(
              child: Text(
                '使用 Google 帳號繼續',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: SeniorTheme.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
