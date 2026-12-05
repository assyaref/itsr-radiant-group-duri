import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_constants.dart';
import '../constants/app_theme.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../utils/formatters.dart';
import 'command_ui.dart';
import 'common.dart';

/// Sidebar groups, in display order.
enum NavSection {
  main('Main'),
  support('IT Support'),
  management('Management'),
  system('System');

  const NavSection(this.label);
  final String label;
}

class NavItem {
  const NavItem(
    this.path,
    this.label,
    this.icon,
    this.selectedIcon, {
    this.section = NavSection.main,
  });
  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final NavSection section;
}

/// Navigation entries visible for a role. Server-side RLS is the real guard;
/// this only hides links a user cannot use.
List<NavItem> navItemsFor(UserModel? user) => [
  const NavItem(
    '/dashboard',
    'Dashboard',
    Icons.dashboard_outlined,
    Icons.dashboard,
  ),
  const NavItem(
    '/tickets',
    'My Tickets',
    Icons.confirmation_number_outlined,
    Icons.confirmation_number,
  ),
  const NavItem(
    '/tickets/new',
    'New Ticket',
    Icons.add_circle_outline,
    Icons.add_circle,
  ),
  if (user?.isStaff ?? false) ...const [
    NavItem(
      '/queue',
      'Support Queue',
      Icons.support_agent_outlined,
      Icons.support_agent,
      section: NavSection.support,
    ),
    NavItem(
      '/summary',
      'Ticket Summary',
      Icons.insert_chart_outlined,
      Icons.insert_chart,
      section: NavSection.support,
    ),
  ],
  if (user?.isAdmin ?? false) ...const [
    NavItem(
      '/admin/users',
      'Users',
      Icons.people_outline,
      Icons.people,
      section: NavSection.management,
    ),
    NavItem(
      '/admin/categories',
      'Categories',
      Icons.category_outlined,
      Icons.category,
      section: NavSection.management,
    ),
    NavItem(
      '/admin/settings',
      'Settings',
      Icons.settings_outlined,
      Icons.settings,
      section: NavSection.system,
    ),
    NavItem(
      '/admin/email-notifications',
      'Email & Notifications',
      Icons.email_outlined,
      Icons.email,
      section: NavSection.system,
    ),
    NavItem(
      '/admin/data',
      'Backup & Data',
      Icons.backup_outlined,
      Icons.backup,
      section: NavSection.system,
    ),
  ],
];

int selectedNavIndex(List<NavItem> items, String location) {
  var best = -1, bestLen = -1;
  for (var i = 0; i < items.length; i++) {
    final p = items[i].path;
    final match = location == p || location.startsWith('$p/');
    if (match && p.length > bestLen) {
      best = i;
      bestLen = p.length;
    }
  }
  if (best == -1 && location.startsWith('/tickets/')) {
    best = items.indexWhere((e) => e.path == '/tickets');
  }
  return best < 0 ? 0 : best;
}

/// Whether the desktop sidebar is collapsed to an icon rail.
final sidebarCollapsedProvider = StateProvider<bool>((_) => false);

const double _expandedWidth = 264;
const double _collapsedWidth = 76;

Color _roleColor(String? role) => switch (role) {
  'administrator' || 'superadmin' => CC.amber,
  'it_support' => CC.green,
  _ => CC.blue,
};

/// Staff (IT Support / Administrator) shell in the "Command Center" look.
/// Everything below it, dialogs included, uses [commandTheme].
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child, required this.location});
  final Widget child;
  final String location;

  /// Employee-designed pages a staff member can still open by URL. They are
  /// built for the light palette, so they keep it inside the console shell.
  static const _lightPages = {'/profile', '/notifications'};

  @override
  Widget build(BuildContext context) => Theme(
    data: commandTheme,
    child: _StaffShell(
      location: location,
      child: _lightPages.contains(location)
          ? Theme(data: AppTheme.lightTheme, child: child)
          : child,
    ),
  );
}

class _StaffShell extends ConsumerWidget {
  const _StaffShell({required this.child, required this.location});
  final Widget child;
  final String location;

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Sign out',
      message: 'Akhiri sesi dan keluar dari Command Center?',
      confirmLabel: 'Sign out',
    );
    if (ok) await ref.read(authControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    final items = navItemsFor(user);
    final selected = selectedNavIndex(items, location);
    final desktop = isDesktop(context);
    final current = items[selected];
    final wide = MediaQuery.sizeOf(context).width >= 1100;

    final appBar = AppBar(
      titleSpacing: desktop ? 24 : null,
      toolbarHeight: 62,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (items.any((e) => e.section != NavSection.main))
            ExcludeSemantics(
              child: Text(
                '// ${current.section.label.toUpperCase()}',
                style: CC.monoStyle(size: 10, color: CC.faint, spacing: 1.8),
              ),
            ),
          const SizedBox(height: 3),
          Text(
            current.label,
            style: CC.monoStyle(
              size: desktop ? 17 : 15,
              weight: FontWeight.w700,
              spacing: 0.8,
            ),
          ),
        ],
      ),
      actions: [
        if (wide) ...const [
          LiveFeedChip(),
          SizedBox(width: 8),
          ConsoleChip(label: 'SESSION SECURE'),
          SizedBox(width: 8),
          ClockChip(),
          SizedBox(width: 20),
        ],
      ],
      shape: const Border(bottom: BorderSide(color: CC.line)),
    );

    if (desktop) {
      final collapsed = ref.watch(sidebarCollapsedProvider);
      return Scaffold(
        body: Column(
          children: [
            const ClassificationBar(),
            Expanded(
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: collapsed ? _collapsedWidth : _expandedWidth,
                    child: _Sidebar(
                      user: user,
                      items: items,
                      selected: selected,
                      collapsed: collapsed,
                      onToggle: () =>
                          ref.read(sidebarCollapsedProvider.notifier).state =
                              !collapsed,
                      onNavigate: (path) => context.go(path),
                      onSignOut: () => _signOut(context, ref),
                    ),
                  ),
                  Expanded(
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      child: Scaffold(appBar: appBar, body: child),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(62 + 28),
        child: Column(
          children: [
            const ClassificationBar(compact: true),
            Expanded(child: appBar),
          ],
        ),
      ),
      drawer: Drawer(
        width: 288,
        backgroundColor: CC.sidebar,
        shape: const RoundedRectangleBorder(),
        child: _Sidebar(
          user: user,
          items: items,
          selected: selected,
          collapsed: false,
          onNavigate: (path) {
            Navigator.pop(context);
            context.go(path);
          },
          onSignOut: () {
            Navigator.pop(context);
            _signOut(context, ref);
          },
        ),
      ),
      body: child,
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.user,
    required this.items,
    required this.selected,
    required this.collapsed,
    required this.onNavigate,
    required this.onSignOut,
    this.onToggle,
  });
  final UserModel? user;
  final List<NavItem> items;
  final int selected;
  final bool collapsed;
  final ValueChanged<String> onNavigate;
  final VoidCallback onSignOut;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    // While the width animates, render the compact layout until the full
    // layout actually fits — avoids overflow mid-transition.
    builder: (context, c) => _build(collapsed || c.maxWidth < 220),
  );

  Widget _build(bool collapsed) {
    final children = <Widget>[];
    NavSection? lastSection;
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (item.section != lastSection) {
        children.add(
          _SectionHeader(
            label: item.section.label,
            collapsed: collapsed,
            first: lastSection == null,
          ),
        );
        lastSection = item.section;
      }
      children.add(
        _NavTile(
          item: item,
          selected: i == selected,
          collapsed: collapsed,
          onTap: () => onNavigate(item.path),
        ),
      );
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: CC.sidebar,
        border: Border(right: BorderSide(color: CC.line)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Brand(collapsed: collapsed, onToggle: onToggle),
            _PoweredBy(collapsed: collapsed),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                children: children,
              ),
            ),
            _UserCard(user: user, collapsed: collapsed),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: _SidebarButton(
                icon: Icons.power_settings_new_rounded,
                label: 'Sign out',
                collapsed: collapsed,
                color: CC.redSoft,
                borderColor: CC.redLine,
                onTap: onSignOut,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.collapsed, this.onToggle});
  final bool collapsed;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    // The ITSR logo is navy/blue, so it sits on a light tile to stay legible
    // on the dark sidebar.
    final logo = Container(
      width: collapsed ? 48 : 56,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE6EDF5),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: CC.greenLine, width: 2),
      ),
      child: Image.asset(
        AppConstants.logoAsset,
        fit: BoxFit.contain,
        semanticLabel: 'Logo ITSR',
        errorBuilder: (_, _, _) =>
            const Icon(Icons.shield_outlined, color: CC.bg, size: 22),
      ),
    );

    final toggle = onToggle == null
        ? null
        : IconButton(
            tooltip: collapsed ? 'Expand sidebar' : 'Collapse sidebar',
            onPressed: onToggle,
            visualDensity: VisualDensity.compact,
            icon: Icon(
              collapsed
                  ? Icons.keyboard_double_arrow_right_rounded
                  : Icons.keyboard_double_arrow_left_rounded,
              color: CC.faint,
              size: 20,
            ),
          );

    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          children: [
            logo,
            if (toggle != null) ...[const SizedBox(height: 6), toggle],
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 12),
      child: Row(
        children: [
          logo,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${AppConstants.appShortName} // CC',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CC.monoStyle(
                    size: 15,
                    weight: FontWeight.w700,
                    spacing: 1.6,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'COMMAND CENTER',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CC.monoStyle(size: 10, color: CC.muted, spacing: 1.6),
                ),
              ],
            ),
          ),
          ?toggle,
        ],
      ),
    );
  }
}

/// "POWERED BY ASSYAREF.DEV" badge under the brand.
class _PoweredBy extends StatelessWidget {
  const _PoweredBy({required this.collapsed});
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    const icon = Icon(Icons.code_rounded, color: CC.green, size: 20);
    if (collapsed) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: Tooltip(message: 'Powered by ${CC.brand}', child: icon),
      );
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: CC.greenBg,
        border: Border.all(color: CC.greenLine),
      ),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'POWERED BY',
                  style: CC.monoStyle(size: 9, color: CC.muted, spacing: 2),
                ),
                const SizedBox(height: 3),
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'ASSYAREF'),
                      TextSpan(
                        text: '.DEV',
                        style: CC.monoStyle(
                          size: 13,
                          weight: FontWeight.w700,
                          color: CC.green,
                          spacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  style: CC.monoStyle(
                    size: 13,
                    weight: FontWeight.w700,
                    spacing: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.label,
    required this.collapsed,
    required this.first,
  });
  final String label;
  final bool collapsed;
  final bool first;

  @override
  Widget build(BuildContext context) {
    if (collapsed) {
      return first
          ? const SizedBox(height: 4)
          : const Padding(
              padding: EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              child: Divider(height: 1, color: CC.line),
            );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(12, first ? 6 : 16, 12, 6),
      child: ExcludeSemantics(
        child: Text(
          label.toUpperCase(),
          style: CC.monoStyle(size: 10, color: CC.faint, spacing: 1.8),
        ),
      ),
    );
  }
}

class _NavTile extends StatefulWidget {
  const _NavTile({
    required this.item,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });
  final NavItem item;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.selected;
    final item = widget.item;
    final fg = active ? CC.green : (_hover ? CC.ink : CC.text);
    final bg = active ? CC.greenBg : (_hover ? CC.hover : Colors.transparent);
    final line = active
        ? CC.greenLine
        : (_hover ? CC.lineStrong : Colors.transparent);

    Widget tile = Semantics(
      button: true,
      selected: active,
      label: widget.collapsed ? item.label : null,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 40,
            margin: const EdgeInsets.symmetric(vertical: 1.5),
            padding: EdgeInsets.symmetric(
              horizontal: widget.collapsed ? 0 : 12,
            ),
            decoration: BoxDecoration(
              color: bg,
              border: Border.all(color: line),
            ),
            child: Row(
              mainAxisAlignment: widget.collapsed
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                Icon(
                  active ? item.selectedIcon : item.icon,
                  color: fg,
                  size: 19,
                ),
                if (!widget.collapsed) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CC.monoStyle(
                        size: 12.5,
                        color: fg,
                        weight: active ? FontWeight.w700 : FontWeight.w500,
                        spacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (widget.collapsed) {
      tile = Tooltip(
        message: item.label,
        excludeFromSemantics: true,
        child: tile,
      );
    }
    return tile;
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({required this.user, required this.collapsed});
  final UserModel? user;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final name = user?.fullName ?? '';
    final roleColor = _roleColor(user?.role);
    final avatar = Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: CC.panel,
        border: Border.all(color: roleColor.withValues(alpha: 0.7)),
      ),
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: CC.monoStyle(
          size: 15,
          weight: FontWeight.w700,
          color: roleColor,
          spacing: 0,
        ),
      ),
    );

    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Tooltip(
            message: '$name • ${Fmt.role(user?.role)}',
            child: avatar,
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CC.panel,
        border: Border.all(color: CC.lineStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Text(
              'OPERATOR',
              style: CC.monoStyle(size: 9.5, color: CC.faint, spacing: 2),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              avatar,
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: CC.ink,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user?.employeeNumber ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CC.monoStyle(
                        size: 10.5,
                        color: CC.muted,
                        spacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(width: 8, height: 8, color: roleColor),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'CLEARANCE: ${Fmt.role(user?.role).toUpperCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CC.monoStyle(
                    size: 10,
                    weight: FontWeight.w700,
                    color: roleColor,
                    spacing: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SidebarButton extends StatefulWidget {
  const _SidebarButton({
    required this.icon,
    required this.label,
    required this.collapsed,
    required this.color,
    required this.borderColor,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool collapsed;
  final Color color;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  State<_SidebarButton> createState() => _SidebarButtonState();
}

class _SidebarButtonState extends State<_SidebarButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    Widget button = Semantics(
      button: true,
      label: widget.collapsed ? widget.label : null,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 42,
            decoration: BoxDecoration(
              color: _hover
                  ? widget.color.withValues(alpha: 0.1)
                  : Colors.transparent,
              border: Border.all(color: widget.borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(widget.icon, color: widget.color, size: 18),
                if (!widget.collapsed) ...[
                  const SizedBox(width: 10),
                  Text(
                    widget.label,
                    style: CC.monoStyle(
                      size: 12.5,
                      weight: FontWeight.w700,
                      color: widget.color,
                      spacing: 1.2,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    if (widget.collapsed) {
      button = Tooltip(
        message: widget.label,
        excludeFromSemantics: true,
        child: button,
      );
    }
    return button;
  }
}
