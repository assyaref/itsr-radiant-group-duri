import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_constants.dart';
import '../constants/app_theme.dart';
import '../models/activity_model.dart';
import '../models/ticket_model.dart';
import '../models/ticket_stats.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/tickets_provider.dart';
import '../utils/formatters.dart';
import '../widgets/command_ui.dart';
import '../widgets/common.dart';
import 'employee/employee_home_screen.dart';

/// Role-aware dashboard: employees see their own tickets; IT Support and
/// administrators get a command-center view of the whole queue.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    if (user == null) return const LoadingView();
    if (!user.isStaff) return EmployeeHomeScreen(user: user);

    Future<void> refresh() async {
      ref.invalidate(ticketStatsProvider);
      ref.invalidate(recentActivityProvider);
      ref.invalidate(ticketListProvider(TicketScope.assignedToMe));
    }

    return ColoredBox(
      color: context.pal.surface,
      child: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CommandHeader(user: user),
                    const SizedBox(height: 24),
                    const CommandSectionTitle('Support queue'),
                    _StatsSection(
                      scope: 'all',
                      onTap: () => context.go('/queue'),
                    ),
                    const SizedBox(height: 28),
                    LayoutBuilder(
                      builder: (context, c) {
                        const assigned = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            CommandSectionTitle('Assigned to me'),
                            _AssignedToMe(),
                          ],
                        );
                        const activity = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            CommandSectionTitle(
                              'Recent activity',
                              color: CC.greenSoft,
                            ),
                            _RecentActivity(),
                          ],
                        );
                        if (c.maxWidth < 860) {
                          return const Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              assigned,
                              SizedBox(height: 28),
                              activity,
                            ],
                          );
                        }
                        return const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: assigned),
                            SizedBox(width: 20),
                            Expanded(child: activity),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 28),
                    const CommandSectionTitle('My tickets'),
                    Consumer(
                      builder: (context, ref, _) {
                        final stats = ref.watch(ticketStatsProvider('mine'));
                        return stats.when(
                          loading: () =>
                              const SizedBox(height: 130, child: LoadingView()),
                          error: (e, _) => ErrorView(
                            error: e,
                            onRetry: () =>
                                ref.invalidate(ticketStatsProvider('mine')),
                          ),
                          data: (TicketStats s) => _StatGrid(
                            children: [
                              _StatCard(
                                label: 'Tiket Saya',
                                value: s.total,
                                icon: Icons.confirmation_number_outlined,
                                color: CC.blue,
                                onTap: () => context.go('/tickets'),
                              ),
                              _StatCard(
                                label: 'Diproses',
                                value: s.inProgress,
                                icon: Icons.build_circle_outlined,
                                color: CC.amber,
                                onTap: () => context.go('/tickets'),
                              ),
                              _StatCard(
                                label: 'Open',
                                value: s.open,
                                icon: Icons.mark_email_unread_outlined,
                                color: CC.red,
                                onTap: () => context.go('/tickets'),
                              ),
                              _StatCard(
                                label: 'Selesai',
                                value: s.resolved,
                                icon: Icons.check_circle_outline,
                                color: CC.green,
                                onTap: () => context.go('/tickets'),
                              ),
                              _StatCard(
                                label: 'Closed',
                                value: s.closed,
                                icon: Icons.lock_outline,
                                color: CC.muted,
                                onTap: () => context.go('/tickets'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 28),
                    const CommandSectionTitle('Tiket Terbaru'),
                    const _RecentTickets(),
                    const SizedBox(height: 32),
                    const BrandFooter(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Console header: "COMMAND OVERVIEW", greeting, live status chips, quick
/// actions and the "needs attention" counter.
class _CommandHeader extends ConsumerWidget {
  const _CommandHeader({required this.user});
  final UserModel user;

  static String _greeting(int hour) => switch (hour) {
    < 11 => 'Selamat pagi',
    < 15 => 'Selamat siang',
    < 18 => 'Selamat sore',
    _ => 'Selamat malam',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(ticketStatsProvider('all')).valueOrNull;
    final attention = stats == null ? null : stats.open + stats.inProgress;
    final first = user.fullName.split(' ').first;
    final roleColor = user.isAdmin ? CC.amber : CC.green;

    final headline = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Text(
            '// DASHBOARD',
            style: CC.monoStyle(size: 11, color: CC.muted, spacing: 2.2),
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          header: true,
          child: Text(
            'COMMAND OVERVIEW',
            style: CC.monoStyle(
              size: 28,
              weight: FontWeight.w700,
              spacing: 1,
              height: 1.1,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${_greeting(DateTime.now().hour)}, $first. Ringkasan seluruh tiket '
          'IT Support ${AppConstants.appName} secara real-time.',
          style: const TextStyle(color: CC.text, fontSize: 13.5, height: 1.4),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            const LiveFeedChip(),
            ConsoleChip(
              label: 'CLEARANCE: ${Fmt.role(user.role).toUpperCase()}',
              color: roleColor,
              border: roleColor.withValues(alpha: 0.5),
            ),
            const ClockChip(),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            const _ConsoleAction(
              'Buat Tiket',
              Icons.add_rounded,
              '/tickets/new',
            ),
            const _ConsoleAction(
              'Antrian',
              Icons.support_agent_rounded,
              '/queue',
            ),
            const _ConsoleAction(
              'Ringkasan',
              Icons.insights_rounded,
              '/summary',
            ),
            if (user.isAdmin) ...const [
              _ConsoleAction('Pengguna', Icons.group_rounded, '/admin/users'),
              _ConsoleAction(
                'Backup & Data',
                Icons.backup_rounded,
                '/admin/data',
              ),
            ],
          ],
        ),
      ],
    );

    final counter = SizedBox(
      width: 220,
      child: HudPanel(
        accent: CC.red,
        padding: const EdgeInsets.all(18),
        onTap: () => context.go('/queue'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PERLU DITANGANI',
              style: CC.monoStyle(size: 10.5, color: CC.muted, spacing: 1.6),
            ),
            const SizedBox(height: 12),
            Text(
              attention == null ? '–' : attention.toString().padLeft(2, '0'),
              style: CC.monoStyle(
                size: 44,
                weight: FontWeight.w700,
                color: CC.red,
                spacing: 0,
                height: 1,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'tiket open + diproses',
              style: TextStyle(color: CC.text, fontSize: 12.5),
            ),
            if (stats != null && stats.unassigned > 0) ...[
              const SizedBox(height: 6),
              Text(
                '${stats.unassigned} belum ditugaskan',
                style: CC.monoStyle(
                  size: 11.5,
                  weight: FontWeight.w700,
                  color: CC.amber,
                  spacing: 0.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.only(bottom: 22),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: CC.line)),
      ),
      child: LayoutBuilder(
        builder: (context, c) => c.maxWidth < 680
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [headline, const SizedBox(height: 18), counter],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: headline),
                  const SizedBox(width: 24),
                  counter,
                ],
              ),
      ),
    );
  }
}

/// Square, bordered quick-action button in the console face.
class _ConsoleAction extends StatelessWidget {
  const _ConsoleAction(this.label, this.icon, this.path);
  final String label;
  final IconData icon;
  final String path;

  @override
  Widget build(BuildContext context) => Material(
    color: CC.panel,
    shape: const RoundedRectangleBorder(side: BorderSide(color: CC.lineStrong)),
    child: InkWell(
      onTap: () => context.go(path),
      hoverColor: CC.hover,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: CC.green, size: 17),
            const SizedBox(width: 8),
            Text(
              label,
              style: CC.monoStyle(
                size: 12,
                weight: FontWeight.w600,
                spacing: 0.6,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Queue KPIs: HUD cards + the status distribution bar.
class _StatsSection extends ConsumerWidget {
  const _StatsSection({required this.scope, this.onTap});
  final String scope;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(ticketStatsProvider(scope));
    return stats.when(
      loading: () => const SizedBox(height: 120, child: LoadingView()),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(ticketStatsProvider(scope)),
      ),
      data: (TicketStats s) {
        final total = s.total == 0 ? 1 : s.total;
        final cards = [
          _KpiCard(
            label: 'Unassigned',
            caption: 'Belum ditugaskan',
            value: s.unassigned,
            share: s.unassigned / total,
            icon: Icons.inbox_rounded,
            color: CC.red,
            onTap: onTap,
          ),
          _KpiCard(
            label: 'Total tickets',
            caption: 'Semua tiket',
            value: s.total,
            share: 1,
            icon: Icons.confirmation_number_rounded,
            color: CC.ink,
            onTap: onTap,
          ),
          _KpiCard(
            label: 'Open',
            caption: 'Menunggu',
            value: s.open,
            share: s.open / total,
            icon: Icons.mark_email_unread_rounded,
            color: CC.blue,
            onTap: onTap,
          ),
          _KpiCard(
            label: 'In progress',
            caption: 'Sedang diproses',
            value: s.inProgress,
            share: s.inProgress / total,
            icon: Icons.build_circle_rounded,
            color: CC.amber,
            onTap: onTap,
          ),
          _KpiCard(
            label: 'Resolved',
            caption: 'Selesai',
            value: s.resolved,
            share: s.resolved / total,
            icon: Icons.verified_rounded,
            color: CC.green,
            onTap: onTap,
          ),
          _KpiCard(
            label: 'Closed',
            caption: 'Ditutup',
            value: s.closed,
            share: s.closed / total,
            icon: Icons.lock_rounded,
            color: CC.muted,
            onTap: onTap,
          ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, c) {
                final cols = c.maxWidth >= 1000
                    ? 6
                    : c.maxWidth >= 640
                    ? 3
                    : 2;
                const gap = 14.0;
                final w = (c.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final k in cards) SizedBox(width: w, child: k),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            _StatusBar(stats: s),
          ],
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.caption,
    required this.value,
    required this.share,
    required this.icon,
    required this.color,
    this.onTap,
  });
  final String label;
  final String caption;
  final int value;
  final double share;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => HudPanel(
    accent: color,
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 18),
            const Spacer(),
            Text(
              value.toString().padLeft(2, '0'),
              style: CC.monoStyle(
                size: 28,
                weight: FontWeight.w700,
                color: color,
                spacing: 0,
                height: 1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CC.monoStyle(size: 12, weight: FontWeight.w700, spacing: 0.8),
        ),
        const SizedBox(height: 2),
        Text(
          caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: CC.muted),
        ),
        const SizedBox(height: 10),
        Stack(
          children: [
            Container(height: 4, color: CC.track),
            FractionallySizedBox(
              widthFactor: share.clamp(0, 1).toDouble(),
              child: Container(height: 4, color: color),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Part-to-whole of the ticket states: one segmented bar with a legend that
/// carries name + count, so state is never identified by color alone. Each
/// segment has a tooltip.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.stats});
  final TicketStats stats;

  @override
  Widget build(BuildContext context) {
    final parts = [
      ('Open', stats.open, CC.blue),
      ('In progress', stats.inProgress, CC.amber),
      ('Resolved', stats.resolved, CC.green),
      ('Closed', stats.closed, CC.muted),
    ];
    final sum = parts.fold<int>(0, (a, p) => a + p.$2);
    return HudPanel(
      accent: CC.lineStrong,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Distribusi status tiket',
            style: CC.monoStyle(size: 12, weight: FontWeight.w700, spacing: 1),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 10,
            child: sum == 0
                ? Container(color: CC.track)
                : Row(
                    children: [
                      for (final (i, p) in parts.indexed)
                        if (p.$2 > 0)
                          Expanded(
                            flex: p.$2,
                            child: Tooltip(
                              message:
                                  '${p.$1}: ${p.$2} (${(p.$2 * 100 / sum).round()}%)',
                              child: Container(
                                margin: EdgeInsets.only(
                                  right: i == parts.length - 1 ? 0 : 3,
                                ),
                                color: p.$3,
                              ),
                            ),
                          ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              for (final p in parts)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 10, height: 10, color: p.$3),
                    const SizedBox(width: 6),
                    Text(
                      '${p.$1} ',
                      style: const TextStyle(fontSize: 12.5, color: CC.muted),
                    ),
                    Text(
                      '${p.$2}',
                      style: CC.monoStyle(
                        size: 12.5,
                        weight: FontWeight.w700,
                        spacing: 0,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AssignedToMe extends ConsumerWidget {
  const _AssignedToMe();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(ticketListProvider(TicketScope.assignedToMe));
    return list.when(
      loading: () => const SizedBox(height: 120, child: LoadingView()),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () =>
            ref.invalidate(ticketListProvider(TicketScope.assignedToMe)),
      ),
      data: (s) {
        final active = s.items.where((t) => !t.isFinished).take(5).toList();
        if (active.isEmpty) {
          return const HudPanel(
            accent: CC.lineStrong,
            padding: EdgeInsets.all(20),
            child: Row(
              children: [
                Icon(Icons.task_alt, color: CC.green),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Nothing assigned to you right now',
                    style: TextStyle(color: CC.text),
                  ),
                ),
              ],
            ),
          );
        }
        return Column(
          children: [
            for (final t in active)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TicketTileCompact(ticket: t),
              ),
          ],
        );
      },
    );
  }
}

class _RecentTickets extends ConsumerWidget {
  const _RecentTickets();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(ticketListProvider(TicketScope.mine));
    return list.when(
      loading: () => const SizedBox(height: 140, child: LoadingView()),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () =>
            ref.read(ticketListProvider(TicketScope.mine).notifier).refresh(),
      ),
      data: (s) {
        final recent = s.items.take(5).toList();
        if (recent.isEmpty) {
          return const HudPanel(
            accent: CC.lineStrong,
            padding: EdgeInsets.all(20),
            child: EmptyView(
              icon: Icons.inbox_outlined,
              title: 'No tickets yet',
              message: 'Having an IT problem? Create a ticket.',
            ),
          );
        }
        return Column(
          children: [
            for (final t in recent)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TicketTileCompact(ticket: t),
              ),
          ],
        );
      },
    );
  }
}

String _activityTag(String action) => switch (action) {
  ActivityModel.actionCreated => '[NEW ]',
  ActivityModel.actionAssigned => '[ASGN]',
  ActivityModel.actionResolved => '[DONE]',
  ActivityModel.actionReopened => '[ALRT]',
  ActivityModel.actionClosed => '[CLSD]',
  ActivityModel.actionPriorityChanged => '[PRIO]',
  ActivityModel.actionCategoryChanged => '[CATG]',
  _ => '[STAT]',
};

String _hms(DateTime d) {
  final t = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}

/// Activity feed as a terminal log (`tail -f audit.log`).
class _RecentActivity extends ConsumerWidget {
  const _RecentActivity();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = ref.watch(recentActivityProvider);
    return activity.when(
      loading: () => const SizedBox(height: 100, child: LoadingView()),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(recentActivityProvider),
      ),
      data: (items) => Container(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 12),
        decoration: BoxDecoration(
          color: CC.terminal,
          border: Border.all(color: CC.greenLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: ExcludeSemantics(
                child: Text(
                  'TAIL -F AUDIT.LOG',
                  style: CC.monoStyle(size: 10, color: CC.faint, spacing: 1.6),
                ),
              ),
            ),
            if (items.isEmpty)
              const EmptyView(
                icon: Icons.history,
                title: 'No activity yet',
                message: 'Updates on your tickets will appear here.',
              ),
            for (final a in items)
              InkWell(
                onTap: () => context.push('/tickets/${a.ticketId}'),
                hoverColor: CC.hover,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _hms(a.createdAt),
                        style: CC.monoStyle(
                          size: 11.5,
                          color: CC.faint,
                          spacing: 0,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _activityTag(a.action),
                        style: CC.monoStyle(
                          size: 11.5,
                          weight: FontWeight.w700,
                          color: context.pal.tone(activityColor(a.action)),
                          spacing: 0,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${a.ticketNumber ?? ''} ${describeActivity(a)}'
                                  .trim(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: CC.monoStyle(
                                size: 12,
                                color: const Color(0xFFC9D6E3),
                                spacing: 0,
                                height: 1.5,
                              ),
                            ),
                            Text(
                              [
                                if (a.ticketSubject != null) a.ticketSubject!,
                                Fmt.relative(a.createdAt),
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: CC.muted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: ExcludeSemantics(
                child: Ticker1s(
                  builder: (context, now) => Text(
                    '> menunggu event berikutnya${now.second.isEven ? '_' : ' '}',
                    style: CC.monoStyle(
                      size: 12,
                      color: CC.greenSoft,
                      spacing: 0,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData activityIcon(String action) => switch (action) {
  ActivityModel.actionCreated => Icons.add_circle_outline,
  ActivityModel.actionAssigned => Icons.person_add_alt,
  ActivityModel.actionResolved => Icons.check_circle_outline,
  ActivityModel.actionReopened => Icons.replay,
  ActivityModel.actionClosed => Icons.lock_outline,
  ActivityModel.actionPriorityChanged => Icons.flag_outlined,
  ActivityModel.actionCategoryChanged => Icons.category_outlined,
  _ => Icons.sync_alt,
};

Color activityColor(String action) => switch (action) {
  ActivityModel.actionCreated => AppTheme.primary,
  ActivityModel.actionAssigned => const Color(0xFF7C3AED),
  ActivityModel.actionResolved => const Color(0xFF10B981),
  ActivityModel.actionReopened => const Color(0xFFEF4444),
  ActivityModel.actionClosed => const Color(0xFF6B7280),
  _ => const Color(0xFFF59E0B),
};

String describeActivity(ActivityModel a) {
  final who = a.actorName ?? 'System';
  return switch (a.action) {
    ActivityModel.actionCreated => 'created by $who',
    ActivityModel.actionAssigned =>
      a.newValue == null ? 'unassigned by $who' : 'assigned by $who',
    ActivityModel.actionResolved => 'resolved by $who',
    ActivityModel.actionReopened => 'reopened by $who',
    ActivityModel.actionClosed => 'closed by $who',
    ActivityModel.actionPriorityChanged =>
      'priority ${Fmt.priority(a.oldValue)} → ${Fmt.priority(a.newValue)} by $who',
    ActivityModel.actionCategoryChanged =>
      'category ${a.oldValue} → ${a.newValue} by $who',
    _ => 'status ${Fmt.status(a.oldValue)} → ${Fmt.status(a.newValue)} by $who',
  };
}

/// Compact ticket tile used in dashboard lists: a "case file" row.
class TicketTileCompact extends StatelessWidget {
  const TicketTileCompact({super.key, required this.ticket});
  final TicketModel ticket;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Card(
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(pal.isCommand ? 4 : 12),
        onTap: () => context.push('/tickets/${ticket.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: pal.surface,
                  borderRadius: BorderRadius.circular(pal.isCommand ? 3 : 10),
                  border: pal.isCommand
                      ? Border.all(color: CC.lineStrong)
                      : null,
                ),
                child: Icon(
                  pal.isCommand
                      ? Icons.folder_open_outlined
                      : Icons.confirmation_number,
                  size: 20,
                  color: pal.isCommand ? CC.green : pal.muted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ticket.ticketNumber,
                      style: pal.isCommand
                          ? CC.monoStyle(
                              size: 12.5,
                              weight: FontWeight.w700,
                              color: CC.green,
                              spacing: 0.6,
                            )
                          : TextStyle(
                              color: pal.ink,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      ticket.subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: pal.isCommand ? pal.ink : pal.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusChip(ticket.status),
                  const SizedBox(height: 6),
                  PriorityChip(ticket.priority),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stat card (single column).
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });
  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => HudPanel(
    accent: color,
    onTap: onTap,
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$value',
                style: CC.monoStyle(
                  size: 22,
                  weight: FontWeight.w700,
                  color: color,
                  spacing: 0,
                ),
              ),
              Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: CC.muted, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Horizontal stat grid: 2 cards on phones, 4 on wide screens.
class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final cols = c.maxWidth >= 900
          ? 5
          : c.maxWidth >= 560
          ? 3
          : 2;
      const gap = 12.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: w, child: child),
        ],
      );
    },
  );
}
