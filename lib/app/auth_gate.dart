import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/contracts/contracts.dart';
import '../features/focus/focus_controller.dart';
import 'home_shell.dart';
import 'theme.dart';
import 'widgets/error_view.dart';
import 'widgets/loading_view.dart';

/// Shows the signed-in app, or the sign-in flow, from Danial's auth state.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Stream<AppUser?> _auth;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthService>().authStateChanges();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: _auth,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            body: ErrorView(
              message: "Couldn't check whether you're signed in. "
                  'Check your connection and try again.',
              onRetry: () => setState(() {
                _auth = context.read<AuthService>().authStateChanges();
              }),
            ),
          );
        }
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: LoadingView());
        }
        final user = snap.data;
        if (user == null) return const _SignedOut();

        // One focus controller per signed-in user, so a new account never
        // inherits another's session.
        return ChangeNotifierProvider<FocusController>(
          key: ValueKey(user.uid),
          create: (context) =>
              FocusController(context.read<SessionRepository>())..init(),
          child: const HomeShell(),
        );
      },
    );
  }
}

/// TODO(danial): replace with the login/register screens.
class _SignedOut extends StatelessWidget {
  const _SignedOut();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Text(
            'You are signed out.',
            style: theme.textTheme.bodyLarge,
          ),
        ),
      ),
    );
  }
}
