import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/contracts/contracts.dart';
import '../features/auth/login_screen.dart';
import '../features/focus/focus_controller.dart';
import 'home_shell.dart';
import 'widgets/error_view.dart';
import 'widgets/loading_view.dart';

/// Shows the signed-in app, or Danial's sign-in flow, from the auth state.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, this.signedOut = const LoginScreen()});

  /// Shown while nobody is signed in.
  final Widget signedOut;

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
        if (user == null) return widget.signedOut;

        // One focus controller per signed-in user, so a new account never
        // inherits another's session. The user is provided for screens that
        // need their own ID (the leaderboard).
        return MultiProvider(
          key: ValueKey(user.uid),
          providers: [
            Provider<AppUser>.value(value: user),
            ChangeNotifierProvider<FocusController>(
              // Created at sign-in, not when Focus is first opened, so a
              // session left over from a previous run is reconciled
              // straight away.
              lazy: false,
              create: (context) =>
                  FocusController(
                context.read<SessionRepository>(),
                uid: user.uid,
              )..init(),
            ),
          ],
          child: const HomeShell(),
        );
      },
    );
  }
}

