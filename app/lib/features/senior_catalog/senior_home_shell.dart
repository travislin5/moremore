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
  int? _openCourseCount;

  void _triggerRefresh() {
    setState(() => _refreshSignal++);
  }

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return '早安';
    if (hour >= 12 && hour < 18) return '午安';
    return '晚安';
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
    if (loggedIn == true && mounted) {
      if (widget.auth.user?.isVendorAdmin ?? false) {
        widget.auth.markInitialAdminRedirectDone();
        Navigator.of(context).pushReplacementNamed('/admin');
        return;
      }
      _triggerRefresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.user;
    final greeting = _timeGreeting();
    final headlineText = _selectedIndex == 0
        ? (user != null ? '$greeting，${user.displayName}' : '$greeting，歡迎來上課')
        : '我的課程';
    final subtitleText = _selectedIndex == 0
        ? (_openCourseCount != null
            ? '目前有 $_openCourseCount 堂精選課程開放報名'
            : '挑選喜歡的社區好課，輕鬆一鍵報名')
        : '查看即將上課時間與學習紀錄';

    return Scaffold(
      body: Column(
        children: [
          // Clean, bright editorial header
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: SeniorTheme.surface,
              border: Border(
                bottom: BorderSide(color: SeniorTheme.border, width: 1),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(7),
                                    decoration: BoxDecoration(
                                      color: SeniorTheme.primary,
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: const Icon(
                                      Icons.wb_sunny_rounded,
                                      size: 20,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Text(
                                    '樂齡學堂',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      color: SeniorTheme.ink,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ],
                              ),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _HeaderPillButton(
                                    icon: Icons.format_size_rounded,
                                    label: '字體',
                                    onTap: () => showFontSizeSheet(
                                      context,
                                      widget.fontScale,
                                    ),
                                  ),
                                  if (user?.isVendorAdmin ?? false)
                                    _HeaderPillButton(
                                      icon: Icons.dashboard_rounded,
                                      label: '後台',
                                      onTap: () => Navigator.of(context)
                                          .pushReplacementNamed('/admin'),
                                    ),
                                  if (user == null)
                                    _HeaderPillButton(
                                      icon: Icons.login_rounded,
                                      label: '登入',
                                      primary: true,
                                      onTap: () => _openLogin(),
                                    )
                                  else
                                    _HeaderPillButton(
                                      icon: Icons.logout_rounded,
                                      label: '登出',
                                      onTap: () async {
                                        await widget.auth.logout();
                                        _triggerRefresh();
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          headlineText,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: SeniorTheme.ink,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subtitleText,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                            color: SeniorTheme.inkSecondary,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: IndexedStack(
                  index: _selectedIndex,
                  children: [
                    SeniorCatalogScreen(
                      auth: widget.auth,
                      refreshSignal: _refreshSignal,
                      onEnrollmentChanged: _triggerRefresh,
                      onCourseCountChanged: (count) {
                        if (_openCourseCount != count && mounted) {
                          setState(() => _openCourseCount = count);
                        }
                      },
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
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: SeniorTheme.border, width: 1),
          ),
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

class _HeaderPillButton extends StatelessWidget {
  const _HeaderPillButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final bg = primary ? SeniorTheme.primary : SeniorTheme.background;
    final fg = primary ? Colors.white : SeniorTheme.ink;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
