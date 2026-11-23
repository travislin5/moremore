import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/auth/login_screen.dart';
import 'package:senior_course_app/features/senior_catalog/senior_catalog_screen.dart';
import 'package:senior_course_app/features/senior_schedule/senior_schedule_screen.dart';

class SeniorHomeShell extends StatefulWidget {
  const SeniorHomeShell({
    required this.auth,
    super.key,
  });

  final AuthController auth;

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
        title: Text(_selectedIndex == 0 ? '探索課程' : '我的課程'),
        actions: [
          if (user?.isVendorAdmin ?? false)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: TextButton.icon(
                onPressed: () => widget.auth.setViewingPublicAsAdmin(false),
                icon: const Icon(Icons.dashboard_rounded),
                label: const Text('管理後台', style: TextStyle(fontSize: 18)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: user == null
                ? TextButton.icon(
                    onPressed: () => _openLogin(),
                    icon: const Icon(Icons.login_rounded),
                    label: const Text('登入', style: TextStyle(fontSize: 18)),
                  )
                : TextButton.icon(
                    onPressed: () async {
                      await widget.auth.logout();
                      _triggerRefresh();
                    },
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('登出', style: TextStyle(fontSize: 18)),
                  ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                color: SeniorTheme.surface,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Text(
                  user != null
                      ? '您好，${user.displayName}！歡迎來上課'
                      : '歡迎來到樂齡學堂！可直接瀏覽課程，報名時再登入即可',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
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
                        promptMessage: '登入後即可查看您已報名的課程',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
          _triggerRefresh();
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: '探索課程',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note_rounded),
            label: '我的課程',
          ),
        ],
      ),
    );
  }
}
