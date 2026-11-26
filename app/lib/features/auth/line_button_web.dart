import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:senior_course_app/core/config/app_config.dart';

@JS('startLineWebLogin')
external void _startLineWebLogin(
  JSString channelId,
  JSFunction onSuccess,
  JSFunction onError,
);

/// Pure Flutter LINE Login button for Web that launches LINE's official
/// OAuth 2.1 authorization popup synchronously on tap.
class LineSignInButton extends StatelessWidget {
  const LineSignInButton({
    required this.onWebAuthCode,
    required this.onWebError,
    this.disabled = false,
    super.key,
  });

  final void Function(String code, String redirectUri) onWebAuthCode;
  final ValueChanged<String> onWebError;
  final bool disabled;

  static const Color _lineGreen = Color(0xFF06C755);

  void _handleTap() {
    _startLineWebLogin(
      AppConfig.lineChannelId.toJS,
      ((JSString code, JSString redirectUri) {
        onWebAuthCode(code.toDart, redirectUri.toDart);
      }).toJS,
      ((JSString err) {
        onWebError(err.toDart);
      }).toJS,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: disabled ? null : _handleTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: _lineGreen,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'LINE',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: _lineGreen,
                  letterSpacing: 0.4,
                  height: 1.0,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Flexible(
              child: Text(
                '使用 LINE 帳號繼續',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
