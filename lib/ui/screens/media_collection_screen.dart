import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/feedback_form/feedback_form_bloc.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../services/media_picker_service.dart';
import '../widgets/common.dart';
import 'thank_you_screen.dart';

/// Screen 4 — attach screenshots, images or videos, then submit.
class MediaCollectionScreen extends StatelessWidget {
  const MediaCollectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<FeedbackFormBloc, FeedbackFormState>(
      listenWhen: (p, c) => p.submitStatus != c.submitStatus && c.submitStatus == SubmitStatus.success,
      listener: (context, state) {
        Navigator.of(context).pushAndRemoveUntil(
          PageRouteBuilder<void>(
            transitionDuration: const Duration(milliseconds: 500),
            pageBuilder: (_, _, _) => ThankYouScreen(reporterName: state.name.trim()),
            transitionsBuilder: (_, a, _, child) => FadeTransition(
              opacity: a,
              child: ScaleTransition(
                scale: Tween(begin: 0.96, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOut)),
                child: child,
              ),
            ),
          ),
          (route) => route.isFirst,
        );
      },
      child: BlocBuilder<FeedbackFormBloc, FeedbackFormState>(
        builder: (context, state) {
          final bloc = context.read<FeedbackFormBloc>();
          return PopScope(
            canPop: !state.isSubmitting,
            child: Scaffold(
              appBar: AppBar(),
              bottomNavigationBar: BottomActionBar(
                footnote: 'Files are saved to Downloads/Feedback/Media',
                child: PrimaryButton(
                  label: state.media.isEmpty ? 'Submit without media' : 'Submit feedback',
                  icon: Icons.arrow_upward_rounded,
                  loading: state.isSubmitting,
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    final owner = context.read<AuthBloc>().state.owner;
                    if (owner != null) bloc.add(FeedbackSubmitted(owner));
                  },
                ),
              ),
              body: SafeArea(
                bottom: false,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                  children: [
                    const StepHeader(
                      step: 3,
                      total: 3,
                      title: 'Show us the issue',
                      subtitle: 'Screenshots or a short screen recording make bugs much easier to fix. Optional.',
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: _SourceTile(
                            tile: AppColors.sky,
                            icon: Icons.photo_library_rounded,
                            label: 'Gallery',
                            onTap: () => bloc.add(const MediaPickRequested(MediaSource.gallery)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SourceTile(
                            tile: AppColors.peach,
                            icon: Icons.photo_camera_rounded,
                            label: 'Photo',
                            onTap: () => bloc.add(const MediaPickRequested(MediaSource.cameraPhoto)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SourceTile(
                            tile: AppColors.lavender,
                            icon: Icons.videocam_rounded,
                            label: 'Video',
                            onTap: () => bloc.add(const MediaPickRequested(MediaSource.cameraVideo)),
                          ),
                        ),
                      ],
                    ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.2, curve: Curves.easeOutCubic),
                    InlineBanner(message: state.mediaMessage, isError: false),
                    const SizedBox(height: 24),
                    SectionTitle(
                      'Attachments',
                      trailing: TagPill(
                        label: '${state.media.length} / ${FeedbackFormState.maxMedia}',
                        tile: AppColors.neutral,
                        dense: true,
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: state.media.isEmpty && !state.isPicking
                          ? const _EmptyMedia()
                          : _MediaGrid(
                              media: state.media,
                              picking: state.isPicking,
                              onRemove: (i) => bloc.add(MediaRemoved(i)),
                            ),
                    ),
                    InlineBanner(message: state.submitStatus == SubmitStatus.failure ? state.submitError : null),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({required this.tile, required this.icon, required this.label, required this.onTap});
  final Tile tile;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.94,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(color: tile.bg, borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: tile.fg, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyMedia extends StatelessWidget {
  const _EmptyMedia();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('empty'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 24),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(color: AppColors.canvas, shape: BoxShape.circle),
            child: const Icon(Icons.add_photo_alternate_rounded, size: 26, color: AppColors.inkSoft),
          )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: 0, end: -4, duration: 1400.ms, curve: Curves.easeInOut),
          const SizedBox(height: 14),
          Text('No attachments yet', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Add up to ${FeedbackFormState.maxMedia} images or videos.',
            style: const TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _MediaGrid extends StatelessWidget {
  const _MediaGrid({required this.media, required this.picking, required this.onRemove});
  final List<PickedMedia> media;
  final bool picking;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      key: const ValueKey('grid'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
      ),
      itemCount: media.length + (picking ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == media.length) {
          return Container(
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16)),
          ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1200.ms, color: Colors.white);
        }
        final m = media[i];
        return ClipRRect(
          key: ValueKey(m.localPath),
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (m.kind == MediaKind.image)
                Image.file(
                  File(m.localPath),
                  fit: BoxFit.cover,
                  cacheWidth: 300,
                  errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.surface),
                )
              else
                ColoredBox(
                  color: AppColors.lavender.bg,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.play_circle_fill_rounded, color: AppColors.lavender.fg, size: 34),
                      const SizedBox(height: 4),
                      Text(
                        _size(m.sizeBytes),
                        style: TextStyle(color: AppColors.lavender.fg, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              Positioned(
                top: 6,
                right: 6,
                child: GestureDetector(
                  onTap: () => onRemove(i),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
                    child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 250.ms).scale(begin: const Offset(0.85, 0.85), curve: Curves.easeOutBack);
      },
    );
  }

  static String _size(int bytes) {
    if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }
}
