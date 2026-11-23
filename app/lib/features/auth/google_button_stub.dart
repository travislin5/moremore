import 'package:flutter/material.dart';

/// Native iOS / Android senior-friendly Google Sign-In button.
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    required this.onMobilePressed,
    this.disabled = false,
    super.key,
  });

  final VoidCallback onMobilePressed;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: disabled ? null : onMobilePressed,
        icon: const Icon(Icons.g_mobiledata_rounded, size: 34),
        label: const Text('使用 Google 帳號登入'),
      ),
    );
  }
}
