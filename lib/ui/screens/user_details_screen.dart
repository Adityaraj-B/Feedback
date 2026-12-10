import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/export/export_bloc.dart';
import '../../blocs/feedback_form/feedback_form_bloc.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/owner_sheet.dart';
import 'bug_description_screen.dart';
import 'dashboard_screen.dart';

/// Screen 2 — who is reporting the issue.
class UserDetailsScreen extends StatelessWidget {
  const UserDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final owner = context.select((AuthBloc b) => b.state.owner);
    return BlocListener<FeedbackFormBloc, FeedbackFormState>(
      listenWhen: (p, c) => c.advanceTick != p.advanceTick && c.advancedFrom == FormStep.userDetails,
      listener: (context, _) {
        FocusScope.of(context).unfocus();
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BugDescriptionScreen()));
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 24,
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppMark(size: 32),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Feedback',
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          actions: [
            RoundIconButton(
              tooltip: 'Dashboard',
              icon: Icons.space_dashboard_rounded,
              onTap: () => openDashboard(context),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 20, left: 8),
              child: Pressable(
                scale: 0.9,
                onTap: () => showOwnerSheet(context),
                child: OwnerAvatar(name: owner?.displayName ?? '', photoUrl: owner?.photoUrl, radius: 21),
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomActionBar(
          child: PrimaryButton(
            label: 'Continue',
            icon: Icons.arrow_forward_rounded,
            onPressed: () => context.read<FeedbackFormBloc>().add(const UserDetailsSubmitted()),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: BlocBuilder<FeedbackFormBloc, FeedbackFormState>(
            builder: (context, state) {
              final bloc = context.read<FeedbackFormBloc>();
              return AutofillGroup(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                  children: [
                    const _CollectedBanner(),
                    const SizedBox(height: 24),
                    const StepHeader(
                      step: 1,
                      total: 3,
                      title: 'Who is reporting?',
                      subtitle: 'We will use these details to follow up on the issue.',
                    ),
                    const SizedBox(height: 28),
                    ..._staggered([
                      SyncedTextField(
                        label: 'Full name',
                        hint: 'Jane Cooper',
                        icon: Icons.person_outline_rounded,
                        value: state.name,
                        errorText: state.nameError,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                        onChanged: (v) => bloc.add(ReporterNameChanged(v)),
                      ),
                      SyncedTextField(
                        label: 'Email',
                        hint: 'jane@company.com',
                        icon: Icons.alternate_email_rounded,
                        value: state.email,
                        errorText: state.emailError,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        onChanged: (v) => bloc.add(ReporterEmailChanged(v)),
                      ),
                      SyncedTextField(
                        label: 'Contact number',
                        hint: '+91 98765 43210',
                        icon: Icons.phone_outlined,
                        value: state.phone,
                        errorText: state.phoneError,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        onChanged: (v) => bloc.add(ReporterPhoneChanged(v)),
                        onSubmitted: (_) => bloc.add(const UserDetailsSubmitted()),
                      ),
                    ]),
                    _CompletionHint(progress: state.detailsProgress),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _staggered(List<Widget> fields) => [
        for (var i = 0; i < fields.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: fields[i]
                .animate()
                .fadeIn(delay: (150 + i * 70).ms, duration: 350.ms)
                .slideY(begin: 0.2, curve: Curves.easeOutCubic),
          ),
      ];
}

/// Solid lavender strip with the live entry count; tapping opens the dashboard.
class _CollectedBanner extends StatelessWidget {
  const _CollectedBanner();

  @override
  Widget build(BuildContext context) {
    final count = context.select((ExportBloc b) => b.state.entryCount);
    final tile = AppColors.lavender;
    return Pressable(
      scale: 0.98,
      onTap: () => openDashboard(context),
      child: DecoratedBox(
        decoration: BoxDecoration(color: tile.bg, borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: tile.fg, borderRadius: BorderRadius.circular(11)),
                child: const Icon(Icons.inbox_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...previous, ?current],
                  ),
                  child: Text(
                    '$count collected',
                    key: ValueKey(count),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.ink),
                  ),
                ),
              ),
              Text('View', style: TextStyle(color: tile.fg, fontWeight: FontWeight.w700, fontSize: 13)),
              Icon(Icons.chevron_right_rounded, color: tile.fg, size: 20),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 350.ms);
  }
}

class _CompletionHint extends StatelessWidget {
  const _CompletionHint({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    final done = progress >= 1;
    return Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? AppColors.mint.fg : AppColors.surfaceHigh,
          ),
          child: done ? const Icon(Icons.check_rounded, size: 14, color: Colors.white) : null,
        ),
        const SizedBox(width: 10),
        Text(
          done ? 'All set, looks good' : '${(progress * 3).round()} of 3 fields complete',
          style: const TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}
