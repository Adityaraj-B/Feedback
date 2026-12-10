import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../blocs/feedback_form/feedback_form_bloc.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../data/models/models.dart';
import '../widgets/common.dart';
import 'media_collection_screen.dart';

IconData categoryIcon(BugCategory c) => switch (c) {
      BugCategory.crash => Icons.flash_on_rounded,
      BugCategory.ui => Icons.dashboard_customize_rounded,
      BugCategory.performance => Icons.speed_rounded,
      BugCategory.functionality => Icons.extension_rounded,
      BugCategory.other => Icons.more_horiz_rounded,
    };

/// Screen 3 — what went wrong.
class BugDescriptionScreen extends StatelessWidget {
  const BugDescriptionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocListener<FeedbackFormBloc, FeedbackFormState>(
      listenWhen: (p, c) => c.advanceTick != p.advanceTick && c.advancedFrom == FormStep.bugDescription,
      listener: (context, _) {
        FocusScope.of(context).unfocus();
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MediaCollectionScreen()));
      },
      child: Scaffold(
        appBar: AppBar(),
        bottomNavigationBar: BottomActionBar(
          child: PrimaryButton(
            label: 'Continue',
            icon: Icons.arrow_forward_rounded,
            onPressed: () => context.read<FeedbackFormBloc>().add(const BugDetailsSubmitted()),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: BlocBuilder<FeedbackFormBloc, FeedbackFormState>(
            builder: (context, state) {
              final bloc = context.read<FeedbackFormBloc>();
              final descLen = state.description.trim().length;
              return ListView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                children: [
                  const StepHeader(
                    step: 2,
                    total: 3,
                    title: 'What went wrong?',
                    subtitle: 'A clear title and steps to reproduce help us fix it faster.',
                  ),
                  const SizedBox(height: 28),
                  SyncedTextField(
                    label: 'Issue title',
                    hint: 'e.g. App crashes when tapping “Pay”',
                    icon: Icons.title_rounded,
                    value: state.title,
                    errorText: state.titleError,
                    maxLength: 80,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    onChanged: (v) => bloc.add(BugTitleChanged(v)),
                  ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.2, curve: Curves.easeOutCubic),
                  const SizedBox(height: 22),
                  _Label('Category', theme),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in BugCategory.values)
                        _CategoryChip(
                          category: c,
                          selected: state.category == c,
                          onTap: () => bloc.add(BugCategoryChanged(c)),
                        ),
                    ],
                  ).animate().fadeIn(delay: 220.ms).slideY(begin: 0.2, curve: Curves.easeOutCubic),
                  const SizedBox(height: 22),
                  _Label('Severity', theme),
                  _SeverityPicker(
                    value: state.severity,
                    onChanged: (s) => bloc.add(BugSeverityChanged(s)),
                  ).animate().fadeIn(delay: 290.ms).slideY(begin: 0.2, curve: Curves.easeOutCubic),
                  const SizedBox(height: 22),
                  SyncedTextField(
                    label: 'Description',
                    hint: 'What did you do, what did you expect, and what happened instead?',
                    value: state.description,
                    errorText: state.descriptionError,
                    minLines: 6,
                    maxLines: 12,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (v) => bloc.add(BugDescriptionChanged(v)),
                  ).animate().fadeIn(delay: 360.ms).slideY(begin: 0.2, curve: Curves.easeOutCubic),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 200),
                      style: theme.textTheme.bodySmall!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: descLen >= Validators.descriptionMin ? AppColors.mint.fg : AppColors.subtle,
                      ),
                      child: Text('$descLen / ${Validators.descriptionMax}'),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, this.theme);
  final String text;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: theme.textTheme.labelLarge),
      );
}

/// Pill that fills with the category's solid colour when selected.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category, required this.selected, required this.onTap});
  final BugCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tile = AppColors.category(category);
    final fg = selected ? tile.fg : AppColors.inkSoft;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: selected ? tile.bg : AppColors.surface,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: selected ? tile.fg : Colors.transparent, width: 1.5),
      ),
      child: Pressable(
        scale: 0.94,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(categoryIcon(category), size: 16, color: fg),
              const SizedBox(width: 6),
              Text(category.label, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Four solid tiles; the selected one takes its severity colour.
class _SeverityPicker extends StatelessWidget {
  const _SeverityPicker({required this.value, required this.onChanged});

  final BugSeverity value;
  final ValueChanged<BugSeverity> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final s in BugSeverity.values) ...[
          Expanded(
            child: _SeverityTile(severity: s, selected: s == value, onTap: () => onChanged(s)),
          ),
          if (s != BugSeverity.values.last) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _SeverityTile extends StatelessWidget {
  const _SeverityTile({required this.severity, required this.selected, required this.onTap});
  final BugSeverity severity;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tile = AppColors.severity(severity);
    final level = BugSeverity.values.indexOf(severity) + 1;
    return AnimatedScale(
      scale: selected ? 1 : 0.96,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: 78,
        decoration: BoxDecoration(
          color: selected ? tile.bg : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? tile.fg : Colors.transparent, width: 1.5),
        ),
        child: Pressable(
          scale: 0.94,
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 1; i <= 4; i++)
                    Container(
                      width: 5,
                      height: 6.0 + i * 3,
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                        color: i <= level ? (selected ? tile.fg : AppColors.inkSoft) : AppColors.surfaceHigh,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  severity.label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: selected ? tile.fg : AppColors.inkSoft,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
