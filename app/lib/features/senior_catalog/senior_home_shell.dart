import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/auth/login_screen.dart';
import 'package:senior_course_app/features/senior_catalog/font_size_sheet.dart';
import 'package:senior_course_app/features/senior_catalog/senior_catalog_screen.dart';
import 'package:senior_course_app/features/senior_schedule/senior_schedule_screen.dart';

class SeniorHomeShell extends StatefulWidget {
  const SeniorHomeShell({
    required this.auth,
    required this.fontScale,
    super.key,
  });

  final AuthController auth;
  final FontScaleController fontScale;

  @override
  State<SeniorHomeShell> createState() => _SeniorHomeShellState();
}

class _SeniorHomeShellState extends State<SeniorHomeShell> {
  int _selectedIndex = 0;
  int _refreshSignal = 0;

  void _triggerRefresh() {
    setState(() => _refreshSignal++);
  }

  Future<void> _openLogin({String? promptMessage}) async {
    final loggedIn = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          auth: widget.auth,
          isModal: true,
          promptMessage: promptMessage,
        ),
      ),
    );
    if (loggedIn == true) {
      _triggerRefresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.user;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedIndex == 0 ? '找課程' : '我的課',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          // Visual font-size picker bottom sheet with live preview
          TextButton.icon(
            onPressed: () => showFontSizeSheet(context, widget.fontScale),
            style: TextButton.styleFrom(
              foregroundColor: SeniorTheme.primaryDark,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            icon: const Icon(Icons.format_size_rounded, size: 24),
            label: const Text(
              '字體',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (user?.isVendorAdmin ?? false)
            IconButton(
              tooltip: '管理後台',
              onPressed: () => widget.auth.setViewingPublicAsAdmin(false),
              icon: const Icon(
                Icons.dashboard_rounded,
                size: 28,
                color: SeniorTheme.primary,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: user == null
                ? TextButton.icon(
                    onPressed: () => _openLogin(),
                    icon: const Icon(Icons.login_rounded, size: 24),
                    label: const Text(
                      '登入',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                : TextButton.icon(
                    onPressed: () async {
                      await widget.auth.logout();
                      _triggerRefresh();
                    },
                    icon: const Icon(Icons.logout_rounded, size: 24),
                    label: const Text(
                      '登出',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              if (user != null)
                Container(
                  width: double.infinity,
                  color: SeniorTheme.surface,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Text(
                    '${user.displayName} 您好',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: SeniorTheme.primaryDark,
                    ),
                  ),
                ),
              const Divider(height: 1, color: SeniorTheme.border),
              Expanded(
                child: IndexedStack(
                  index: _selectedIndex,
                  children: [
                    SeniorCatalogScreen(
                      auth: widget.auth,
                      refreshSignal: _refreshSignal,
                      onEnrollmentChanged: _triggerRefresh,
                    ),
                    SeniorScheduleScreen(
                      auth: widget.auth,
                      refreshSignal: _refreshSignal,
                      onEnrollmentChanged: _triggerRefresh,
                      onRequestLogin: () => _openLogin(
                        promptMessage: '請先登入，查看已報名的課',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: SeniorTheme.cardBorder, width: 1.2)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            setState(() => _selectedIndex = index);
            _triggerRefresh();
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore_rounded),
              label: '找課程',
            ),
            NavigationDestination(
              icon: Icon(Icons.event_note_outlined),
              selectedIcon: Icon(Icons.event_note_rounded),
              label: '我的課',
            ),
          ],
        ),
      ),
    );
  }
}
