import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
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

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.user;

    final bodyContent = IndexedStack(
      index: _selectedIndex,
      children: [
        SeniorCatalogScreen(
          api: widget.auth.api,
          refreshSignal: _refreshSignal,
          onEnrollmentChanged: _triggerRefresh,
        ),
        SeniorScheduleScreen(
          api: widget.auth.api,
          refreshSignal: _refreshSignal,
          onEnrollmentChanged: _triggerRefresh,
        ),
      ],
    );

    final scaffold = Scaffold(
      appBar: AppBar(
        title: Text(_selectedIndex == 0 ? '探索課程' : '我的課程'),
        actions: [
          if (kIsWeb && (user?.isVendorAdmin ?? false))
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: () => widget.auth.setSeniorPreviewOnWeb(false),
                icon: const Icon(Icons.dashboard_rounded),
                label: const Text('返回後台', style: TextStyle(fontSize: 18)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: () => widget.auth.logout(),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('登出', style: TextStyle(fontSize: 18)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (user != null)
            Container(
              width: double.infinity,
              color: SeniorTheme.surface,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Text(
                '您好，${user.displayName}！歡迎來上課',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: SeniorTheme.primaryDark,
                ),
              ),
            ),
          const Divider(height: 1, color: SeniorTheme.border),
          Expanded(child: bodyContent),
        ],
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

    // On Web preview, constrain to a comfortable mobile width so testing feels realistic.
    if (kIsWeb) {
      return Container(
        color: const Color(0xFFE5E7EB),
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: scaffold,
        ),
      );
    }

    return scaffold;
  }
}
