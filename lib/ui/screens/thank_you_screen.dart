import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../blocs/export/export_bloc.dart';
import '../../blocs/feedback_form/feedback_form_bloc.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common.dart';

/// Screen 5 — confirmation, then automatic return to User Details.
class ThankYouScreen extends StatefulWidget {
  const ThankYouScreen({super.key, required this.reporterName});

  static const redirectAfter = Duration(seconds: 4);

  final String reporterName;

  @override
  State<ThankYouScreen> createState() => _ThankYouScreenState();
}

class _ThankYouScreenState extends State<ThankYouScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _countdown =
      AnimationController(vsync: this, duration: ThankYouScreen.redirectAfter)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) _goBack();
        });
  bool _left = false;

  @override
  void initState() {
    super.initState();
    // Clear the form for the next person and refresh the entry counter.
    context.read<FeedbackFormBloc>().add(const FeedbackFormReset());
    context.read<ExportBloc>().add(const ExportOverviewRequested());
    _countdown.forward();
  }

  void _goBack() {
    if (_left || !mounted) return;
    _left = true;
    // User Details is the root route under this one.
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  void dispose() {
    _countdown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = widget.reporterName.split(RegExp(r'\s+')).first;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(flex: 2),
                const _SuccessBadge(),
                const SizedBox(height: 36),
                Text(
                  first.isEmpty ? 'Thank you!' : 'Thank you, $first!',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.displaySmall?.copyWith(fontSize: 34),
                ).animate().fadeIn(delay: 500.ms, duration: 400.ms).slideY(begin: 0.3, curve: Curves.easeOutCubic),
                const SizedBox(height: 12),
                Text(
                  'Your feedback has been saved. Our team will look into it and reach out if we need more details.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ).animate().fadeIn(delay: 650.ms, duration: 400.ms).slideY(begin: 0.3, curve: Curves.easeOutCubic),
                const Spacer(flex: 3),
                AnimatedBuilder(
                  animation: _countdown,
                  builder: (context, _) {
                    final left = (ThankYouScreen.redirectAfter.inSeconds * (1 - _countdown.value)).ceil();
                    return Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(value: _countdown.value, minHeight: 4),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Starting a new entry in ${left}s',
                          style: const TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                PrimaryButton(label: 'New entry now', icon: Icons.add_rounded, secondary: true, onPressed: _goBack),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SuccessBadge extends StatelessWidget {
  const _SuccessBadge();

  @override
  Widget build(BuildContext context) {
    final mint = AppColors.mint;
    return SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 168,
            height: 168,
            decoration: BoxDecoration(color: mint.bg, shape: BoxShape.circle),
          ).animate().scale(begin: const Offset(0.4, 0.4), duration: 600.ms, curve: Curves.easeOutBack).fadeIn(),
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(color: mint.fg, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 50)
                .animate(delay: 350.ms)
                .scale(begin: const Offset(0, 0), duration: 450.ms, curve: Curves.elasticOut),
          ).animate(delay: 200.ms).scale(begin: const Offset(0, 0), duration: 500.ms, curve: Curves.easeOutBack),
          for (var i = 0; i < 10; i++) _Confetti(index: i),
        ],
      ),
    );
  }
}

/// Solid squares and dots that burst outward once.
class _Confetti extends StatelessWidget {
  const _Confetti({required this.index});
  final int index;

  static final _tiles = [AppColors.lavender, AppColors.rose, AppColors.sky, AppColors.lemon, AppColors.peach];

  @override
  Widget build(BuildContext context) {
    final end = Offset.fromDirection(index * (math.pi * 2 / 10) - math.pi / 2, index.isEven ? 96 : 76);
    final size = index.isEven ? 10.0 : 8.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: _tiles[index % _tiles.length].fg,
        borderRadius: BorderRadius.circular(index % 3 == 0 ? 99 : 2),
      ),
    )
        .animate(delay: 450.ms)
        .move(begin: Offset.zero, end: end, duration: 700.ms, curve: Curves.easeOutCubic)
        .rotate(begin: 0, end: index.isEven ? 0.5 : -0.5, duration: 700.ms)
        .fadeOut(delay: 500.ms, duration: 400.ms);
  }
}
