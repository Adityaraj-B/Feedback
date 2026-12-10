import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../blocs/auth/auth_bloc.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/common.dart';

/// Screen 1 — Google sign-in for the device owner.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const AppMark(size: 34),
                          const SizedBox(width: 10),
                          Text('Feedback', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        ],
                      ).animate().fadeIn(duration: 400.ms),
                      const SizedBox(height: 24),
                      const Spacer(),
                      const _Bento(),
                      const SizedBox(height: 32),
                      Text('Bug reports,\nbeautifully captured.', style: theme.textTheme.displaySmall)
                          .animate()
                          .fadeIn(delay: 350.ms, duration: 500.ms)
                          .slideY(begin: 0.3, curve: Curves.easeOutCubic),
                      const SizedBox(height: 12),
                      Text(
                        'Collect reporter details, issue descriptions and screenshots on this device, '
                        'then export everything as a CSV.',
                        style: theme.textTheme.bodyLarge,
                      )
                          .animate()
                          .fadeIn(delay: 450.ms, duration: 500.ms)
                          .slideY(begin: 0.3, curve: Curves.easeOutCubic),
                      const SizedBox(height: 28),
                      const _SignInPanel()
                          .animate()
                          .fadeIn(delay: 550.ms, duration: 500.ms)
                          .slideY(begin: 0.2, curve: Curves.easeOutCubic),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 2×2 bento of solid tiles previewing what the app does.
class _Bento extends StatelessWidget {
  const _Bento();

  Widget _tile(int i, Widget child, {required Color color, double height = 176}) => Container(
        height: height,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(28)),
        child: child,
      )
          .animate()
          .fadeIn(delay: (90 * i).ms, duration: 450.ms)
          .scale(begin: const Offset(0.92, 0.92), curve: Curves.easeOutBack, duration: 550.ms);

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(fontWeight: FontWeight.w800, fontSize: 15, letterSpacing: -0.3, color: AppColors.ink);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              flex: 3,
              child: _tile(
                0,
                color: AppColors.lavender.bg,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _AvatarStack(),
                    const Spacer(),
                    const Text('Jane, Raj & 9 more', style: label),
                    Text(
                      'Reporters this week',
                      style: TextStyle(color: AppColors.lavender.fg, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: _tile(
                1,
                color: AppColors.rose.bg,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(color: AppColors.rose.fg, borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.bug_report_rounded, color: Colors.white, size: 20),
                    )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .rotate(begin: -0.03, end: 0.03, duration: 1600.ms, curve: Curves.easeInOut),
                    const Spacer(),
                    const Text('Checkout\ncrash', style: label),
                    const SizedBox(height: 6),
                    const TagPill(label: 'Critical', tile: Tile(Colors.white, Color(0xFFD1233F)), dense: true),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: _tile(
                2,
                height: 132,
                color: AppColors.mint.bg,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        for (var i = 0; i < 3; i++)
                          Container(
                            width: 28,
                            height: 34,
                            margin: const EdgeInsets.only(right: 5),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                            child: Icon(
                              i == 2 ? Icons.play_arrow_rounded : Icons.image_rounded,
                              size: 16,
                              color: AppColors.mint.fg,
                            ),
                          ),
                      ],
                    ),
                    const Spacer(),
                    const Text('Media', style: label),
                    Text(
                      'Photos & video',
                      style: TextStyle(color: AppColors.mint.fg, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: _tile(
                3,
                height: 132,
                color: AppColors.ink,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.lemon.bg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '.CSV',
                            style: TextStyle(color: AppColors.lemon.fg, fontWeight: FontWeight.w800, fontSize: 11),
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.fingerprint_rounded, color: Colors.white54, size: 22),
                      ],
                    ),
                    const Spacer(),
                    const Text(
                      'One-tap export',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const Text(
                      'Biometric protected',
                      style: TextStyle(color: Colors.white60, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack();

  @override
  Widget build(BuildContext context) {
    final people = [('JC', AppColors.lavender.fg), ('RK', AppColors.sky.fg), ('SA', AppColors.peach.fg)];
    return SizedBox(
      height: 38,
      width: 38.0 + 30 * people.length,
      child: Stack(
        children: [
          for (var i = 0; i < people.length; i++)
            Positioned(
              left: i * 30.0,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: people[i].$2,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.lavender.bg, width: 3),
                ),
                alignment: Alignment.center,
                child: Text(
                  people[i].$1,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
            ),
          Positioned(
            left: people.length * 30.0,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.lavender.bg, width: 3),
              ),
              alignment: Alignment.center,
              child: Text(
                '+9',
                style: TextStyle(color: AppColors.lavender.fg, fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignInPanel extends StatelessWidget {
  const _SignInPanel();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final busy = state.status == AuthStatus.signingIn || state.status == AuthStatus.initial;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrimaryButton(
              label: 'Continue with Google',
              leading: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const GoogleLogo(size: 16),
              ),
              loading: state.status == AuthStatus.signingIn,
              onPressed: busy || !state.firebaseAvailable
                  ? null
                  : () => context.read<AuthBloc>().add(const AuthGoogleSignInRequested()),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_rounded, size: 14, color: AppColors.muted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    state.registeredOwnerHint == null
                        ? 'The first account to sign in becomes the device owner'
                        : 'Registered to ${state.registeredOwnerHint}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            InlineBanner(message: state.message),
          ],
        );
      },
    );
  }
}
