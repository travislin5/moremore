import 'package:flutter/material.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:google_sign_in_web/google_sign_in_web.dart' as web;

/// Renders Google's official GIS button on Flutter Web (required to obtain an `idToken`).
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
    final plugin = GoogleSignInPlatform.instance as web.GoogleSignInPlugin;
    return IgnorePointer(
      ignoring: disabled,
      child: Opacity(
        opacity: disabled ? 0.5 : 1.0,
        child: Center(
          child: SizedBox(
            height: 52,
            child: plugin.renderButton(
              configuration: web.GSIButtonConfiguration(
                type: web.GSIButtonType.standard,
                theme: web.GSIButtonTheme.filledBlue,
                size: web.GSIButtonSize.large,
                text: web.GSIButtonText.continueWith,
                shape: web.GSIButtonShape.rectangular,
                logoAlignment: web.GSIButtonLogoAlignment.left,
                minimumWidth: 320,
                locale: 'zh_TW',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
