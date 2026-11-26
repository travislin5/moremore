import 'package:flutter/material.dart';

/// Stub LINE Login button for native mobile platforms.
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

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: disabled
            ? null
            : () => onWebError('LINE 登入目前支援網頁版瀏覽器，請改用手機號碼或 Google 登入。'),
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
