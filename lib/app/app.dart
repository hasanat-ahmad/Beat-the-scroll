import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/contracts/contracts.dart';
import 'auth_gate.dart';
import 'firebase_backend.dart';
import 'theme.dart';

class BeatTheScrollApp extends StatelessWidget {
  /// Uses the Firebase backend unless tests pass their own.
  const BeatTheScrollApp({
    super.key,
    this.auth = const FirebaseAuthService(),
    this.profiles = const FirebaseProfileRepository(),
    this.sessions = const FirebaseSessionRepository(),
  });

  final AuthService auth;
  final ProfileRepository profiles;
  final SessionRepository sessions;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthService>.value(value: auth),
        Provider<ProfileRepository>.value(value: profiles),
        Provider<SessionRepository>.value(value: sessions),
      ],
      child: MaterialApp(
        title: 'Beat the Scroll',
        debugShowCheckedModeBanner: false,
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        home: const AuthGate(),
      ),
    );
  }
}
