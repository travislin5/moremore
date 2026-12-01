import 'package:flutter/material.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/auth/login_screen.dart';
import 'package:senior_course_app/features/senior_catalog/font_size_sheet.dart';
import 'package:senior_course_app/features/senior_catalog/senior_catalog_screen.dart';
import 'package:senior_course_app/features/senior_schedule/senior_schedule_screen.dart';
import 'package:senior_course_app/models/user.dart';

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
  int _resetSignal = 0;
  String? _lastUserId;

  @override
  void initState() {
    super.initState();
    _lastUserId = widget.auth.user?.id;
    widget.auth.addListener(_handleAuthChanged);
  }

  @override
  void didUpdateWidget(covariant SeniorHomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth) {
      oldWidget.auth.removeListener(_handleAuthChanged);
      widget.auth.addListener(_handleAuthChanged);
    }
    _handleAuthChanged();
  }

  @override
  void dispose() {
    widget.auth.removeListener(_handleAuthChanged);
    super.dispose();
  }

  void _handleAuthChanged() {
    final nextUserId = widget.auth.user?.id;
    if (nextUserId == _lastUserId) return;
    final prevUserId = _lastUserId;
    _lastUserId = nextUserId;
    if (!mounted) return;
    setState(() {
      // When switching directly from one signed-in account to another, return to Catalog.
      if (prevUserId != null &&
          nextUserId != null &&
          prevUserId != nextUserId) {
        _selectedIndex = 0;
      }
    });
  }

  void _triggerRefresh() {
    setState(() => _refreshSignal++);
  }

  void _goToDefaultHome() {
    setState(() {
      _selectedIndex = 0;
      _resetSignal++;
    });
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

  Future<void> _openAccountSheet(AppUser user) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final phone = user.phoneNumber?.trim() ?? '';
        final formattedPhone = phone.length == 10 && phone.startsWith('09')
            ? '${phone.substring(0, 4)}-${phone.substring(4, 7)}-${phone.substring(7)}'
            : phone;
        final initial = user.displayName.trim().isNotEmpty
            ? user.displayName.trim().characters.first
            : '學';

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: SeniorTheme.cardBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: SeniorTheme.enrolledBg,
                      child: Text(
                        initial,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: SeniorTheme.enrolledFg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  user.displayName,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: SeniorTheme.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE7F5EE),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.circle,
                                      size: 8,
                                      color: Color(0xFF2E7D5B),
                                    ),
                                    SizedBox(width: 5),
                                    Text(
                                      '已登入',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF2E7D5B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (formattedPhone.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              '手機：$formattedPhone',
                              style: const TextStyle(
                                fontSize: 16,
                                color: SeniorTheme.inkSecondary,
                              ),
                            ),
                          ],
                          if (user.email.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              user.email,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                color: SeniorTheme.inkSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(height: 1),
                const SizedBox(height: 16),
                if (user.isVendorAdmin) ...[
                  SizedBox(
                    height: 54,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.of(ctx).pop('admin'),
                      icon: const Icon(Icons.dashboard_rounded, size: 22),
                      label: const Text('前往管理後台'),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                SizedBox(
                  height: 54,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(ctx).pop('logout'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: SeniorTheme.dangerFg,
                      backgroundColor: SeniorTheme.dangerBg,
                      side: BorderSide(
                        color: SeniorTheme.dangerFg.withValues(alpha: 0.35),
                        width: 1.3,
                      ),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 22),
                    label: const Text('登出帳號'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 48,
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text(
                      '關閉',
                      style: TextStyle(fontSize: 17),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted) return;
    if (action == 'admin') {
      Navigator.of(context).pushReplacementNamed('/admin');
    } else if (action == 'logout') {
      await widget.auth.logout();
      _triggerRefresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.user;
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    return Scaffold(
      body: Column(
        children: [
          // Slim pinned top navigation bar (~62px) so almost the entire screen scrolls!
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
                  constraints: BoxConstraints(maxWidth: isWide ? 1080 : 720),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 11,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (isWide) ...[
                          _BrandHomeButton(onTap: _goToDefaultHome),
                          const SizedBox(width: 28),
                          _TopNavTabButton(
                            icon: Icons.explore_rounded,
                            label: '找課程',
                            selected: _selectedIndex == 0,
                            onTap: () {
                              if (_selectedIndex == 0) {
                                _goToDefaultHome();
                              } else {
                                setState(() => _selectedIndex = 0);
                                _triggerRefresh();
                              }
                            },
                          ),
                          const SizedBox(width: 8),
                          _TopNavTabButton(
                            icon: Icons.event_note_rounded,
                            label: '我的課',
                            selected: _selectedIndex == 1,
                            onTap: () {
                              setState(() => _selectedIndex = 1);
                              _triggerRefresh();
                            },
                          ),
                          const Spacer(),
                        ] else
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _BrandHomeButton(
                                onTap: _goToDefaultHome,
                                constrainText: true,
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        _HeaderPillButton(
                          icon: Icons.format_size_rounded,
                          label: '字體',
                          onTap: () => showFontSizeSheet(
                            context,
                            widget.fontScale,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (user == null)
                          _HeaderPillButton(
                            icon: Icons.person_outline_rounded,
                            label: '登入',
                            primary: true,
                            onTap: () => _openLogin(),
                          )
                        else
                          _LoggedInAccountChip(
                            user: user,
                            onTap: () => _openAccountSheet(user),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                SeniorCatalogScreen(
                  auth: widget.auth,
                  refreshSignal: _refreshSignal,
                  resetSignal: _resetSignal,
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
      bottomNavigationBar: isWide
          ? null
          : Container(
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: SeniorTheme.border, width: 1),
                ),
              ),
              child: NavigationBar(
                selectedIndex: _selectedIndex,
                onDestinationSelected: (index) {
                  if (index == 0 && _selectedIndex == 0) {
                    _goToDefaultHome();
                    return;
                  }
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

class _BrandHomeButton extends StatelessWidget {
  const _BrandHomeButton({
    required this.onTap,
    this.constrainText = false,
  });

  final VoidCallback onTap;
  final bool constrainText;

  @override
  Widget build(BuildContext context) {
    const titleText = Text(
      '樂齡學堂',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 19.5,
        fontWeight: FontWeight.w700,
        color: SeniorTheme.ink,
        letterSpacing: 0.6,
      ),
    );

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          child: Row(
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
              const SizedBox(width: 9),
              if (constrainText) const Flexible(child: titleText) else titleText,
            ],
          ),
        ),
      ),
    );
  }
}

class _TopNavTabButton extends StatelessWidget {
  const _TopNavTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? SeniorTheme.primarySoft : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? SeniorTheme.primary : SeniorTheme.inkSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? SeniorTheme.primary : SeniorTheme.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoggedInAccountChip extends StatelessWidget {
  const _LoggedInAccountChip({
    required this.user,
    required this.onTap,
  });

  final AppUser user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final trimmed = user.displayName.trim();
    final chars = trimmed.characters;
    final initial = chars.isNotEmpty ? chars.first : '學';
    final shortLabel =
        chars.length <= 4 ? trimmed : '${chars.take(3)}…';

    return Material(
      color: const Color(0xFFE7F5EE),
      shape: StadiumBorder(
        side: BorderSide(
          color: const Color(0xFF2E7D5B).withValues(alpha: 0.45),
          width: 1.4,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 5, 10, 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: const Color(0xFF2E7D5B),
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        height: 1.0,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 7),
              Text(
                shortLabel.isNotEmpty ? shortLabel : '我的帳號',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1F5B42),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: Color(0xFF1F5B42),
              ),
            ],
          ),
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
