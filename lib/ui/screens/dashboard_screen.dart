import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/dashboard/dashboard_bloc.dart';
import '../../blocs/export/export_bloc.dart';
import '../../core/di/injection.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../widgets/common.dart';
import '../widgets/owner_sheet.dart';
import 'bug_description_screen.dart' show categoryIcon;
import 'feedback_detail_screen.dart';

/// Pushes the dashboard with a fresh [DashboardBloc] that immediately asks
/// for biometric unlock.
Future<void> openDashboard(BuildContext context) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider(
          create: (_) => getIt<DashboardBloc>()..add(const DashboardOpened()),
          child: const DashboardScreen(),
        ),
      ),
    );

/// Owner-only overview: bento stats, trend, breakdowns, grouped reports.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<DashboardBloc, DashboardState>(
          listenWhen: (p, c) => c.message != null && c.message != p.message && c.isUnlocked,
          listener: (context, state) => ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.message!))),
        ),
        BlocListener<DashboardBloc, DashboardState>(
          listenWhen: (p, c) => p.deletedId != c.deletedId && c.deletedId != null,
          listener: (context, _) => context.read<ExportBloc>().add(const ExportOverviewRequested()),
        ),
      ],
      child: BlocBuilder<DashboardBloc, DashboardState>(
        buildWhen: (p, c) => p.isUnlocked != c.isUnlocked || p.status != c.status,
        builder: (context, state) {
          return Scaffold(
            backgroundColor: state.isUnlocked ? AppColors.page : AppColors.canvas,
            appBar: AppBar(
              title: const Text('Dashboard'),
              actions: [
                if (state.isUnlocked) ...[
                  RoundIconButton(
                    tooltip: 'Export CSV',
                    icon: Icons.ios_share_rounded,
                    tile: const Tile(AppColors.canvas, AppColors.ink),
                    onTap: () => _showExport(context),
                  ),
                  const SizedBox(width: 16),
                ],
              ],
            ),
            body: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: switch (state.status) {
                DashboardStatus.locked || DashboardStatus.unlocking => _LockedView(state: state),
                DashboardStatus.failure => _LockedView(state: state),
                DashboardStatus.loading when state.entries.isEmpty =>
                  const Center(child: CircularProgressIndicator()),
                _ => const _Overview(),
              },
            ),
          );
        },
      ),
    );
  }

  void _showExport(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: context.read<ExportBloc>(),
        child: const _ExportSheet(),
      ),
    );
  }
}

// ---------------------------------------------------------------- locked

class _LockedView extends StatelessWidget {
  const _LockedView({required this.state});
  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = state.status == DashboardStatus.unlocking;
    return SafeArea(
      key: const ValueKey('locked'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          children: [
            const Spacer(),
            SizedBox(
              width: 180,
              height: 180,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(color: AppColors.lavender.bg, shape: BoxShape.circle),
                  )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .scale(begin: const Offset(0.92, 0.92), end: const Offset(1, 1), duration: 1400.ms),
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: AppColors.lavender.fg,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Icon(Icons.fingerprint_rounded, size: 52, color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Text('Owner access only', style: theme.textTheme.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            Text(
              'Reports contain people’s contact details. Confirm it’s you to view them.',
              style: theme.textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            InlineBanner(message: state.message),
            const Spacer(),
            PrimaryButton(
              label: 'Unlock dashboard',
              icon: Icons.lock_open_rounded,
              loading: busy,
              onPressed: () => context.read<DashboardBloc>().add(const DashboardOpened()),
            ),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- overview

class _Overview extends StatelessWidget {
  const _Overview();

  @override
  Widget build(BuildContext context) {
    final owner = context.select((AuthBloc b) => b.state.owner);
    return BlocBuilder<DashboardBloc, DashboardState>(
      builder: (context, state) {
        final bloc = context.read<DashboardBloc>();
        final visible = state.visible;
        final groups = _groupByDay(visible);
        final first = (owner?.displayName ?? '').split(' ').first;
        return RefreshIndicator(
          color: AppColors.ink,
          backgroundColor: AppColors.canvas,
          onRefresh: () async {
            bloc.add(const DashboardRefreshed());
            await bloc.stream.firstWhere((s) => s.status == DashboardStatus.ready);
          },
          child: CustomScrollView(
            key: const ValueKey('overview'),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                sliver: SliverList.list(
                  children: [
                    Text(
                      first.isEmpty ? 'Overview' : 'Hi, $first',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ).animate().fadeIn(duration: 300.ms),
                    const SizedBox(height: 4),
                    Text(
                      state.stats.total == 1
                          ? '1 report collected on this device'
                          : '${state.stats.total} reports collected on this device',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 20),
                    _HeroCard(stats: state.stats),
                    const SizedBox(height: 12),
                    _MiniTiles(stats: state.stats),
                    const SizedBox(height: 12),
                    _SeverityCard(stats: state.stats, selected: state.severityFilter),
                    const SizedBox(height: 12),
                    _CategoryCard(stats: state.stats, selected: state.categoryFilter),
                    const SizedBox(height: 32),
                    SectionTitle(
                      'Reports',
                      trailing: TagPill(
                        label: state.hasFilters ? '${visible.length} of ${state.entries.length}' : '${visible.length}',
                        tile: const Tile(AppColors.canvas, AppColors.inkSoft),
                      ),
                    ),
                    SyncedTextField(
                      value: state.query,
                      hint: 'Search title, description or reporter',
                      icon: Icons.search_rounded,
                      fillColor: AppColors.canvas,
                      textInputAction: TextInputAction.search,
                      onChanged: (v) => bloc.add(DashboardQueryChanged(v)),
                    ),
                    const SizedBox(height: 12),
                    _SeverityFilterRow(selected: state.severityFilter),
                    if (state.categoryFilter != null) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: InputChip(
                          label: Text(state.categoryFilter!.label),
                          avatar: Icon(categoryIcon(state.categoryFilter!), size: 16),
                          onDeleted: () => bloc.add(const DashboardCategoryFilterChanged(null)),
                          backgroundColor: AppColors.category(state.categoryFilter!).bg,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                  ],
                ),
              ),
              if (visible.isEmpty)
                SliverToBoxAdapter(child: _EmptyList(filtered: state.entries.isNotEmpty))
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                  sliver: SliverList.list(
                    children: [
                      for (final g in groups) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 16, 4, 10),
                          child: Text(
                            g.label.toUpperCase(),
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                        for (var i = 0; i < g.entries.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _EntryCard(entry: g.entries[i])
                                .animate(key: ValueKey(g.entries[i].id))
                                .fadeIn(delay: (40 * i.clamp(0, 6)).ms, duration: 300.ms)
                                .slideY(begin: 0.15, curve: Curves.easeOutCubic),
                          ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  static List<({String label, List<FeedbackEntry> entries})> _groupByDay(List<FeedbackEntry> list) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String labelFor(DateTime t) {
      final days = today.difference(DateTime(t.year, t.month, t.day)).inDays;
      if (days <= 0) return 'Today';
      if (days == 1) return 'Yesterday';
      if (days < 7) return 'This week';
      return 'Earlier';
    }

    final out = <({String label, List<FeedbackEntry> entries})>[];
    for (final e in list) {
      final l = labelFor(e.createdAt);
      if (out.isEmpty || out.last.label != l) {
        out.add((label: l, entries: [e]));
      } else {
        out.last.entries.add(e);
      }
    }
    return out;
  }
}

/// Solid black hero: total count, weekly delta and a 14-day bar chart.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.stats});
  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final daily = stats.daily.isEmpty ? List<int>.filled(DashboardStats.trendDays, 0) : stats.daily;
    final peak = daily.fold<int>(0, (a, b) => b > a ? b : a);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(28),
        boxShadow: AppShadows.lifted,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Total reports',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white60, fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: AppColors.mint.bg, borderRadius: BorderRadius.circular(99)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.trending_up_rounded, size: 14, color: AppColors.mint.fg),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '+${stats.thisWeek} this week',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.mint.fg, fontWeight: FontWeight.w800, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: stats.total.toDouble()),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => Text(
              '${v.round()}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 56,
                height: 1.05,
                fontWeight: FontWeight.w800,
                letterSpacing: -2.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < daily.length; i++) ...[
                  Expanded(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: peak == 0 ? 0 : daily[i] / peak),
                      duration: Duration(milliseconds: 500 + i * 30),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => Container(
                        height: 6 + 58 * v,
                        decoration: BoxDecoration(
                          color: i == daily.length - 1
                              ? AppColors.lemon.bg
                              : (daily[i] > 0 ? Colors.white : Colors.white24),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ),
                  if (i < daily.length - 1) const SizedBox(width: 5),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Row(
            children: [
              Text('14 days ago', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w600)),
              Spacer(),
              Text('Today', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.08, curve: Curves.easeOutCubic);
  }
}

class _MiniTiles extends StatelessWidget {
  const _MiniTiles({required this.stats});
  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final items = [
      (AppColors.rose, Icons.priority_high_rounded, 'High & critical', stats.urgent),
      (AppColors.sky, Icons.calendar_today_rounded, 'Last 7 days', stats.thisWeek),
      (AppColors.mint, Icons.photo_library_rounded, 'With media', stats.withMedia),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          Expanded(
            child: Container(
              height: 118,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: items[i].$1.bg, borderRadius: BorderRadius.circular(24)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(color: items[i].$1.fg, borderRadius: BorderRadius.circular(10)),
                    child: Icon(items[i].$2, color: Colors.white, size: 16),
                  ),
                  const Spacer(),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: items[i].$4.toDouble()),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => Text(
                      '${v.round()}',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -1, height: 1.1),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      items[i].$3,
                      style: TextStyle(color: items[i].$1.fg, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ],
              ),
            )
                .animate()
                .fadeIn(delay: (80 + 60 * i).ms, duration: 350.ms)
                .scale(begin: const Offset(0.94, 0.94), curve: Curves.easeOutCubic),
          ),
          if (i < items.length - 1) const SizedBox(width: 10),
        ],
      ],
    );
  }
}

class _SeverityCard extends StatelessWidget {
  const _SeverityCard({required this.stats, required this.selected});
  final DashboardStats stats;
  final BugSeverity? selected;

  @override
  Widget build(BuildContext context) {
    final total = stats.total;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('By severity'),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 12,
              child: total == 0
                  ? const ColoredBox(color: AppColors.surface)
                  : Row(
                      children: [
                        for (final s in BugSeverity.values)
                          if ((stats.bySeverity[s] ?? 0) > 0)
                            Expanded(
                              flex: stats.bySeverity[s]!,
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                decoration: BoxDecoration(
                                  color: AppColors.severity(s).fg,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                            ),
                      ],
                    ),
            ),
          ).animate().scaleX(begin: 0, alignment: Alignment.centerLeft, duration: 600.ms, curve: Curves.easeOutCubic),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in BugSeverity.values)
                _LegendChip(
                  tile: AppColors.severity(s),
                  label: s.label,
                  count: stats.bySeverity[s] ?? 0,
                  selected: selected == s,
                  onTap: () => context
                      .read<DashboardBloc>()
                      .add(DashboardSeverityFilterChanged(selected == s ? null : s)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({
    required this.tile,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final Tile tile;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: 0.94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? tile.bg : AppColors.surface,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: selected ? tile.fg : Colors.transparent, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: tile.fg, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(width: 6),
              Text('$count', style: TextStyle(color: tile.fg, fontWeight: FontWeight.w800, fontSize: 13)),
            ],
          ),
        ),
      );
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.stats, required this.selected});
  final DashboardStats stats;
  final BugCategory? selected;

  @override
  Widget build(BuildContext context) {
    final max = stats.byCategory.values.fold<int>(0, (a, b) => b > a ? b : a);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
      child: Column(
        children: [
          const SectionTitle('By category'),
          for (final c in BugCategory.values)
            _CategoryRow(
              category: c,
              count: stats.byCategory[c] ?? 0,
              fraction: max == 0 ? 0 : (stats.byCategory[c] ?? 0) / max,
              selected: selected == c,
            ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.count, required this.fraction, required this.selected});
  final BugCategory category;
  final int count;
  final double fraction;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final tile = AppColors.category(category);
    return Pressable(
      scale: 0.98,
      onTap: () => context
          .read<DashboardBloc>()
          .add(DashboardCategoryFilterChanged(selected ? null : category)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: tile.bg, borderRadius: BorderRadius.circular(10)),
              child: Icon(categoryIcon(category), size: 16, color: tile.fg),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 100,
              child: Text(
                category.label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: selected ? FontWeight.w800 : FontWeight.w600, fontSize: 13),
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: Stack(
                  children: [
                    Container(height: 10, color: AppColors.surface),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: fraction),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => FractionallySizedBox(
                        widthFactor: v,
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(color: tile.fg, borderRadius: BorderRadius.circular(99)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: 32,
              child: Text(
                '$count',
                textAlign: TextAlign.right,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeverityFilterRow extends StatelessWidget {
  const _SeverityFilterRow({required this.selected});
  final BugSeverity? selected;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<DashboardBloc>();
    Widget chip(String label, BugSeverity? value) {
      final isSel = selected == value;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Pressable(
          scale: 0.94,
          onTap: () => bloc.add(DashboardSeverityFilterChanged(value)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isSel ? AppColors.ink : AppColors.canvas,
              borderRadius: BorderRadius.circular(99),
              boxShadow: isSel ? null : AppShadows.soft,
            ),
            child: Text(
              label,
              style: TextStyle(
                color: isSel ? Colors.white : AppColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          chip('All', null),
          for (final s in BugSeverity.values.reversed) chip(s.label, s),
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry});
  final FeedbackEntry entry;

  @override
  Widget build(BuildContext context) {
    final sev = AppColors.severity(entry.severity);
    final cat = AppColors.category(entry.category);
    return SoftCard(
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => BlocProvider.value(
            value: context.read<DashboardBloc>(),
            child: FeedbackDetailScreen(id: entry.id),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: cat.bg, borderRadius: BorderRadius.circular(15)),
            child: Icon(categoryIcon(entry.category), color: cat.fg, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(letterSpacing: -0.3),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      timeAgo(entry.createdAt),
                      style: const TextStyle(color: AppColors.subtle, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  entry.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TagPill(label: entry.severity.label, tile: sev, dense: true),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      radius: 9,
                      backgroundColor: AppColors.surfaceHigh,
                      child: Text(
                        OwnerAvatar.initials(entry.reporter.name),
                        style: const TextStyle(fontSize: 7, fontWeight: FontWeight.w800, color: AppColors.inkSoft),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        entry.reporter.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.inkSoft),
                      ),
                    ),
                    if (entry.media.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      const Icon(Icons.attach_file_rounded, size: 14, color: AppColors.muted),
                      Text(
                        '${entry.media.length}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyList extends StatelessWidget {
  const _EmptyList({required this.filtered});
  final bool filtered;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        child: SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
                child: Icon(filtered ? Icons.search_off_rounded : Icons.inbox_rounded, size: 26, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              Text(
                filtered ? 'No reports match' : 'No reports yet',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                filtered ? 'Try a different search or filter.' : 'Submitted feedback will show up here.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
          ),
        ),
      );
}

class _ExportSheet extends StatelessWidget {
  const _ExportSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: BlocBuilder<ExportBloc, ExportState>(
          builder: (context, state) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Export to CSV', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 6),
              Text(
                'Saves all ${state.entryCount} entries to Downloads/Feedback/Exports.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: 'Export to CSV',
                icon: Icons.fingerprint_rounded,
                loading: state.isBusy,
                onPressed: () => context.read<ExportBloc>().add(const ExportRequested()),
              ),
              ExportResultBanner(state: state),
            ],
          ),
        ),
      ),
    );
  }
}
