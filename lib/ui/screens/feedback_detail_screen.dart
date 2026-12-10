import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../blocs/dashboard/dashboard_bloc.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../widgets/common.dart';
import 'bug_description_screen.dart' show categoryIcon;

/// Full view of one report, with attachments and delete.
class FeedbackDetailScreen extends StatelessWidget {
  const FeedbackDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DashboardBloc, DashboardState>(
      listenWhen: (p, c) => c.deletedId == id && p.deletedId != id,
      listener: (context, _) => Navigator.of(context).pop(),
      builder: (context, state) {
        final entry = state.byId(id);
        if (entry == null) return const Scaffold();
        return Scaffold(
          backgroundColor: AppColors.page,
          appBar: AppBar(
            actions: [
              RoundIconButton(
                tooltip: 'Delete report',
                icon: Icons.delete_outline_rounded,
                tile: AppColors.rose,
                onTap: () => _confirmDelete(context, entry),
              ),
              const SizedBox(width: 16),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  TagPill(
                    label: entry.severity.label,
                    tile: AppColors.severity(entry.severity),
                    icon: Icons.signal_cellular_alt_rounded,
                  ),
                  TagPill(
                    label: entry.category.label,
                    tile: AppColors.category(entry.category),
                    icon: categoryIcon(entry.category),
                  ),
                  if (entry.media.isNotEmpty)
                    TagPill(
                      label: '${entry.media.length} file${entry.media.length == 1 ? '' : 's'}',
                      tile: const Tile(AppColors.canvas, AppColors.inkSoft),
                      icon: Icons.attach_file_rounded,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(entry.title, style: Theme.of(context).textTheme.headlineMedium)
                  .animate()
                  .fadeIn(duration: 300.ms)
                  .slideY(begin: 0.2, curve: Curves.easeOutCubic),
              const SizedBox(height: 8),
              Text(
                '${timeAgo(entry.createdAt)} · ${DateFormat('d MMM yyyy, HH:mm').format(entry.createdAt)}',
                style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 24),
              _ReporterCard(reporter: entry.reporter),
              const SizedBox(height: 14),
              _Block(
                title: 'Description',
                child: SelectableText(entry.description, style: const TextStyle(fontSize: 15, height: 1.5)),
              ),
              const SizedBox(height: 14),
              _Block(
                title: 'Device',
                child: Row(
                  children: [
                    const Icon(Icons.smartphone_rounded, size: 18, color: AppColors.muted),
                    const SizedBox(width: 8),
                    Expanded(child: Text(entry.deviceInfo, style: const TextStyle(fontWeight: FontWeight.w500))),
                  ],
                ),
              ),
              if (entry.media.isNotEmpty) ...[
                const SizedBox(height: 24),
                const SectionTitle('Attachments'),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemCount: entry.media.length,
                  itemBuilder: (context, i) => _MediaThumb(media: entry.media[i])
                      .animate()
                      .fadeIn(delay: (50 * i).ms)
                      .scale(begin: const Offset(0.9, 0.9), curve: Curves.easeOutBack),
                ),
                const SizedBox(height: 10),
                Text(
                  'Stored in Download/Feedback/Media',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                'Collected by ${entry.ownerName}',
                style: const TextStyle(color: AppColors.subtle, fontSize: 12),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(BuildContext context, FeedbackEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this report?'),
        content: Text(
          '“${entry.title}” and its ${entry.media.length} attachment(s) will be removed from this device. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.rose.fg, shape: const StadiumBorder()),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if ((ok ?? false) && context.mounted) {
      context.read<DashboardBloc>().add(DashboardEntryDeleted(entry.id));
    }
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: child),
          ],
        ),
      );
}

class _ReporterCard extends StatelessWidget {
  const _ReporterCard({required this.reporter});
  final Reporter reporter;

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, String value) => InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            Clipboard.setData(ClipboardData(text: value));
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text('Copied $value')));
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(icon, size: 16, color: AppColors.muted),
                const SizedBox(width: 10),
                Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500))),
                const Icon(Icons.copy_rounded, size: 14, color: AppColors.subtle),
              ],
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.lavender.bg, borderRadius: BorderRadius.circular(AppTheme.radius)),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.lavender.fg,
                child: Text(
                  OwnerAvatar.initials(reporter.name),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(reporter.name, style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      'Reporter',
                      style: TextStyle(color: AppColors.lavender.fg, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          line(Icons.alternate_email_rounded, reporter.email),
          line(Icons.phone_rounded, reporter.phone),
        ],
      ),
    );
  }
}

/// Thumbnail loaded from MediaStore through the dashboard BLoC.
class _MediaThumb extends StatefulWidget {
  const _MediaThumb({required this.media});
  final StoredMedia media;

  @override
  State<_MediaThumb> createState() => _MediaThumbState();
}

class _MediaThumbState extends State<_MediaThumb> {
  late final Future<Uint8List?> _bytes = context.read<DashboardBloc>().thumbnailFor(widget.media);

  @override
  Widget build(BuildContext context) {
    final isVideo = widget.media.kind == MediaKind.video;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Material(
        color: isVideo ? AppColors.lavender.bg : AppColors.canvas,
        child: InkWell(
          onTap: () => context.read<DashboardBloc>().add(DashboardMediaOpened(widget.media)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              FutureBuilder<Uint8List?>(
                future: _bytes,
                builder: (context, snap) {
                  final bytes = snap.data;
                  if (bytes != null) return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
                  if (snap.connectionState != ConnectionState.done) {
                    return const SizedBox.expand()
                        .animate(onPlay: (c) => c.repeat())
                        .shimmer(duration: 1200.ms, color: Colors.white);
                  }
                  // Videos already get the play badge below.
                  return isVideo ? const SizedBox.expand() : const Icon(Icons.image_rounded, color: AppColors.muted, size: 28);
                },
              ),
              if (isVideo)
                const Center(
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: Color(0xCC0A0A0B),
                    child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
