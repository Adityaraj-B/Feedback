import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/export/export_bloc.dart';
import '../../core/theme/app_theme.dart';
import '../screens/dashboard_screen.dart';
import 'common.dart';

/// Device-owner tools: dashboard, CSV export (biometric gated) and sign-out.
Future<void> showOwnerSheet(BuildContext context) {
  context.read<ExportBloc>().add(const ExportOverviewRequested());
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => MultiBlocProvider(
      providers: [
        BlocProvider.value(value: context.read<AuthBloc>()),
        BlocProvider.value(value: context.read<ExportBloc>()),
      ],
      child: _OwnerSheet(hostContext: context),
    ),
  );
}

class _OwnerSheet extends StatelessWidget {
  const _OwnerSheet({required this.hostContext});

  /// Context under the sheet, used to navigate once the sheet is closed.
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final owner = context.select((AuthBloc b) => b.state.owner);
    if (owner == null) return const SizedBox(height: 120);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: BlocBuilder<ExportBloc, ExportState>(
          builder: (context, state) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    OwnerAvatar(name: owner.displayName, photoUrl: owner.photoUrl, radius: 26),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(owner.displayName, style: theme.textTheme.titleMedium),
                          Text(owner.email, style: const TextStyle(color: AppColors.muted)),
                        ],
                      ),
                    ),
                    TagPill(label: 'Owner', tile: AppColors.lavender, icon: Icons.verified_rounded),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _MiniStat(tile: AppColors.sky, label: 'Entries', value: '${state.entryCount}'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MiniStat(
                        tile: AppColors.lemon,
                        label: 'Owner since',
                        value: DateFormat('d MMM yyyy').format(owner.registeredAt),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  label: 'Open dashboard',
                  icon: Icons.space_dashboard_rounded,
                  onPressed: () {
                    Navigator.of(context).pop();
                    openDashboard(hostContext);
                  },
                ),
                const SizedBox(height: 10),
                PrimaryButton(
                  label: 'Export to CSV',
                  icon: Icons.fingerprint_rounded,
                  secondary: true,
                  loading: state.isBusy,
                  onPressed: () => context.read<ExportBloc>().add(const ExportRequested()),
                ),
                const SizedBox(height: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    switch (state.status) {
                      ExportStatus.authenticating => 'Waiting for fingerprint or screen lock…',
                      ExportStatus.exporting => 'Writing CSV to Downloads…',
                      _ => 'Export asks for your fingerprint, PIN or password.',
                    },
                    key: ValueKey(state.status),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ),
                ExportResultBanner(state: state),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.read<AuthBloc>().add(const AuthSignOutRequested());
                  },
                  style: TextButton.styleFrom(foregroundColor: AppColors.rose.fg),
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Sign out'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.tile, required this.label, required this.value});
  final Tile tile;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: tile.bg, borderRadius: BorderRadius.circular(18)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: tile.fg, fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Text(
                  value,
                  key: ValueKey(value),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
          ],
        ),
      );
}

/// Success card with an Open action, or the error, for an [ExportState].
class ExportResultBanner extends StatelessWidget {
  const ExportResultBanner({super.key, required this.state});
  final ExportState state;

  @override
  Widget build(BuildContext context) {
    final last = state.lastExport;
    if (state.status == ExportStatus.success && last != null) {
      final mint = AppColors.mint;
      return Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            decoration: BoxDecoration(color: mint.bg, borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: mint.fg),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Exported ${last.rowCount} entries',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                      ),
                      Text(
                        last.file.publicPath,
                        style: TextStyle(color: mint.fg, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => context.read<ExportBloc>().add(const ExportOpenRequested()),
                  child: const Text('Open'),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.2, curve: Curves.easeOutCubic),
          if (state.message != null && state.message!.startsWith('No app'))
            InlineBanner(message: state.message, isError: false),
        ],
      );
    }
    return InlineBanner(message: state.status == ExportStatus.failure ? state.message : null);
  }
}
