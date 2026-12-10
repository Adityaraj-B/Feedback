import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'blocs/auth/auth_bloc.dart';
import 'blocs/export/export_bloc.dart';
import 'blocs/feedback_form/feedback_form_bloc.dart';
import 'core/di/injection.dart';
import 'core/theme/app_theme.dart';
import 'ui/screens/login_screen.dart';
import 'ui/widgets/common.dart';
import 'ui/screens/user_details_screen.dart';

class FeedbackApp extends StatelessWidget {
  const FeedbackApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(create: (_) => getIt<AuthBloc>()..add(const AuthStarted())),
        BlocProvider<FeedbackFormBloc>(create: (_) => getIt<FeedbackFormBloc>()),
        BlocProvider<ExportBloc>(create: (_) => getIt<ExportBloc>()),
      ],
      child: MaterialApp(
        title: 'Feedback',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        themeMode: ThemeMode.light,
        home: const AuthGate(),
      ),
    );
  }
}

/// Root route: splash → Login (screen 1) → User Details (screen 2).
/// Any loss of authentication drops back here and clears the form.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listenWhen: (p, c) => p.isAuthenticated != c.isAuthenticated,
      listener: (context, state) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        context.read<FeedbackFormBloc>().add(const FeedbackFormReset());
        if (state.isAuthenticated) {
          context.read<ExportBloc>().add(const ExportOverviewRequested());
          if (state.isWelcome) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Welcome! ${state.owner!.email} is now the owner of this device.')),
            );
          }
        }
      },
      buildWhen: (p, c) =>
          p.isAuthenticated != c.isAuthenticated || (p.status == AuthStatus.initial) != (c.status == AuthStatus.initial),
      builder: (context, state) {
        final Widget child;
        if (state.status == AuthStatus.initial) {
          child = const _Splash();
        } else if (state.isAuthenticated) {
          child = const UserDetailsScreen();
        } else {
          child = const LoginScreen();
        }
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (c, a) => FadeTransition(
            opacity: a,
            child: ScaleTransition(scale: Tween(begin: 0.98, end: 1.0).animate(a), child: c),
          ),
          child: KeyedSubtree(key: ValueKey(child.runtimeType), child: child),
        );
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: AppColors.canvas,
        child: Center(child: AppMark(size: 56)),
      );
}
